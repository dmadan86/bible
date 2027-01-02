import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' show ClientException;
import 'package:meta/meta.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:supabase/supabase.dart';

import '../account/account.dart';
import 'session_store.dart';

/// Accounts of Bible Waves, which live in a Supabase project of its own. Only files in this
/// folder know of Supabase, so that the project can move.
class SupabaseAccounts implements AccountGateway {
  SupabaseAccounts({
    required String address,
    required String key,
    this.ways = const {},
    this.store = const SecureSessionStore(),
  }) : _client = SupabaseClient(
         address,
         key,
         // Codes and tokens need no second step in a browser.
         authOptions: const AuthClientOptions(
           authFlowType: AuthFlowType.implicit,
         ),
       ) {
    _client.auth.onAuthStateChange.listen(_changed, onError: (_) {});
  }

  static const _address = String.fromEnvironment('ACCOUNTS_URL');
  static const _publicKey = String.fromEnvironment('ACCOUNTS_KEY');
  static const _googleServer = String.fromEnvironment('GOOGLE_LOGIN_SERVER');
  static const _googleApple = String.fromEnvironment('GOOGLE_LOGIN_IOS');
  static const _apple = bool.fromEnvironment('APPLE_LOGIN');

  /// What Apple calls this app on Android, where its page opens in the browser.
  static const _appleWeb = String.fromEnvironment('APPLE_LOGIN_WEB');

  /// Needs a mail service that reaches everyone, so it is turned on by itself.
  static const _email = bool.fromEnvironment('EMAIL_LOGIN');

  static SupabaseAccounts? fromBuild() {
    final ways = {
      if (_googleServer != '' &&
          (Platform.isAndroid || Platform.isIOS && _googleApple != ''))
        SignInWay.google,
      if (_apple && Platform.isIOS || _appleWeb != '' && Platform.isAndroid)
        SignInWay.apple,
      if (_email) SignInWay.email,
    };
    return _address == '' || ways.isEmpty
        ? null
        : SupabaseAccounts(address: _address, key: _publicKey, ways: ways);
  }

  final SupabaseClient _client;
  final SessionStore store;
  final _changes = StreamController<Account?>.broadcast();

  /// The last write of the session, so that they stay in order.
  Future<void> _saved = Future.value();

  @override
  final Set<SignInWay> ways;

  @override
  Stream<Account?> get changes => _changes.stream;

  void _changed(AuthState now) {
    final session = now.session;
    if (session == null && now.event != AuthChangeEvent.signedOut) return;
    final text = session == null ? null : jsonEncode(session.toJson());
    _saved = _saved.then((_) => store.write(text)).catchError((_) {});
    _changes.add(_accountOf(session?.user));
  }

  static Account? _accountOf(User? user) {
    if (user == null) return null;
    final about = user.userMetadata ?? const {};
    final names = [
      for (final key in ['display_name', 'full_name', 'name'])
        if (about[key] case final String name when name.trim().isNotEmpty)
          name.trim(),
    ];
    return Account(
      id: user.id,
      email: user.email ?? '',
      name: names.firstOrNull,
      photo: googlePhoto(about['avatar_url'] ?? about['picture']),
    );
  }

  /// The picture at [address], sharp enough for the profile. Null unless it is
  /// with Google, so that an account can't send the app anywhere else.
  @visibleForTesting
  static Uri? googlePhoto(Object? address) {
    final photo = address is String ? Uri.tryParse(address) : null;
    if (photo == null ||
        !photo.isScheme('https') ||
        !photo.host.endsWith('.googleusercontent.com')) {
      return null;
    }
    return photo.replace(
      path: photo.path.replaceFirst(RegExp(r'=s\d+-c$'), '=s256-c'),
    );
  }

  @override
  Future<Account?> restore() async {
    final text = await store.read();
    if (text == null) return null;
    try {
      await _client.auth.setInitialSession(text);
    } on Exception {
      await store.write(null);
      return null;
    }
    return _accountOf(_client.auth.currentUser);
  }

  @override
  Future<void> sendCode(String email) =>
      _try(() => _client.auth.signInWithOtp(email: email));

  @override
  Future<void> confirmCode(String email, String code) => _try(
    () =>
        _client.auth.verifyOTP(email: email, token: code, type: OtpType.email),
  );

  @override
  Future<void> signInWith(SignInWay way) => _try(
    () => switch (way) {
      SignInWay.google => _google(),
      SignInWay.apple => _withApple(),
      SignInWay.email => throw AccountProblem.other,
    },
  );

  static Future<void>? _googleReady;

  /// Google takes it only once in the life of the app.
  static final _googleNonce = _nonce();

  static Future<void> _prepareGoogle() =>
      _googleReady ??= GoogleSignIn.instance.initialize(
        clientId: Platform.isIOS ? _googleApple : null,
        serverClientId: _googleServer,
        nonce: _hashed(_googleNonce),
      );

  Future<void> _google() async {
    try {
      await _prepareGoogle();
      final account = await GoogleSignIn.instance.authenticate();
      final token = account.authentication.idToken;
      if (token == null) throw AccountProblem.other;
      await _client.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: token,
        nonce: _googleNonce,
      );
    } on GoogleSignInException catch (error) {
      if (error.code != GoogleSignInExceptionCode.canceled) rethrow;
    }
  }

  /// Ties the answer of Google or Apple to a question of this app. They see it
  /// only hashed.
  static String _nonce() {
    final random = Random.secure();
    return base64Url.encode([for (var i = 0; i < 32; i++) random.nextInt(256)]);
  }

  static String _hashed(String nonce) =>
      '${sha256.convert(utf8.encode(nonce))}';

  Future<void> _withApple() async {
    final nonce = _nonce();
    try {
      final credential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: _hashed(nonce),
        webAuthenticationOptions: Platform.isAndroid
            ? WebAuthenticationOptions(
                clientId: _appleWeb,
                redirectUri: Uri.parse('$_address/functions/v1/apple-return'),
              )
            : null,
      );
      final token = credential.identityToken;
      if (token == null) throw AccountProblem.other;
      await _client.auth.signInWithIdToken(
        provider: OAuthProvider.apple,
        idToken: token,
        nonce: nonce,
      );
      // Apple tells the name only once.
      final name = [
        credential.givenName,
        credential.familyName,
      ].nonNulls.join(' ').trim();
      if (name.isNotEmpty) {
        await _client.auth.updateUser(
          UserAttributes(data: {'display_name': name}),
        );
      }
    } on SignInWithAppleAuthorizationException catch (error) {
      if (error.code != AuthorizationErrorCode.canceled) rethrow;
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _client.auth.signOut();
    } on Exception {
      // The session is gone from this device before the service is told.
    }
    await _saved;
  }

  @override
  Future<void> delete() async {
    final providers = _client.auth.currentUser?.appMetadata['providers'];
    await _try(() => _client.rpc<void>('delete_my_account'));
    await signOut();
    if (ways.contains(SignInWay.google) &&
        providers is List &&
        providers.contains('google')) {
      await _leaveGoogle();
    }
  }

  /// Takes the app off the list of apps that the reader's Google account is
  /// used with.
  static Future<void> _leaveGoogle() async {
    try {
      await _prepareGoogle();
      await GoogleSignIn.instance.disconnect();
    } on Exception {
      // The account here is gone, and that is what was asked for.
    }
  }

  static Future<void> _try(Future<Object?> Function() work) async {
    try {
      await work();
    } on Exception catch (error) {
      throw _problemOf(error);
    }
  }

  static AccountProblem _problemOf(Exception error) => switch (error) {
    final AccountProblem problem => problem,
    AuthRetryableFetchException() ||
    ClientException() ||
    SocketException() ||
    TimeoutException() => AccountProblem.offline,
    AuthException(statusCode: '429') => AccountProblem.tooOften,
    AuthException(code: 'otp_expired') => AccountProblem.wrongCode,
    AuthException(code: 'email_address_invalid' || 'validation_failed') =>
      AccountProblem.badEmail,
    _ => AccountProblem.other,
  };

  Future<void> close() async {
    await _client.dispose();
    await _changes.close();
  }
}
