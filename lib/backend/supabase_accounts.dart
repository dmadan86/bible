import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' show ClientException;
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:supabase/supabase.dart';

import '../account/account.dart';
import 'session_store.dart';

/// Accounts of Waves, which live in its Supabase project. Only files in this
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

  static SupabaseAccounts? fromBuild() => _address == ''
      ? null
      : SupabaseAccounts(
          address: _address,
          key: _publicKey,
          ways: {
            if (_googleServer != '' && (Platform.isAndroid || Platform.isIOS))
              SignInWay.google,
            if (_apple && Platform.isIOS) SignInWay.apple,
          },
        );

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
    },
  );

  static Future<void>? _googleReady;

  Future<void> _google() async {
    try {
      await (_googleReady ??= GoogleSignIn.instance.initialize(
        clientId: Platform.isIOS ? _googleApple : null,
        serverClientId: _googleServer,
      ));
      final account = await GoogleSignIn.instance.authenticate();
      final token = account.authentication.idToken;
      if (token == null) throw AccountProblem.other;
      await _client.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: token,
      );
    } on GoogleSignInException catch (error) {
      if (error.code != GoogleSignInExceptionCode.canceled) rethrow;
    }
  }

  /// Ties the answer of Apple to this one request.
  static String _nonce() {
    final random = Random.secure();
    return base64Url.encode([for (var i = 0; i < 32; i++) random.nextInt(256)]);
  }

  Future<void> _withApple() async {
    final nonce = _nonce();
    try {
      final credential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: '${sha256.convert(utf8.encode(nonce))}',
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
    await _try(() => _client.functions.invoke('account-delete'));
    await signOut();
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
    FunctionsFetchException() ||
    ClientException() ||
    SocketException() ||
    TimeoutException() => AccountProblem.offline,
    AuthException(statusCode: '429') ||
    FunctionException(status: 429) => AccountProblem.tooOften,
    AuthException(code: 'otp_expired') => AccountProblem.wrongCode,
    AuthException(code: 'email_address_invalid' || 'validation_failed') =>
      AccountProblem.badEmail,
    FunctionException(status: 409) => AccountProblem.ownsCompany,
    _ => AccountProblem.other,
  };

  Future<void> close() async {
    await _client.dispose();
    await _changes.close();
  }
}
