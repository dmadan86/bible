import 'dart:async';
import 'dart:io';

import 'package:bible_app/account/account.dart';
import 'package:bible_app/account/account_screen.dart';
import 'package:bible_app/backend/supabase_accounts.dart';
import 'package:bible_app/user/user_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump_app.dart';

const _reader = Account(id: '1', email: 'ruth@example.org', name: 'Ruth');

/// Sends the code 123456 to everyone.
class FakeAccounts implements AccountGateway {
  FakeAccounts({this.current});

  Account? current;
  AccountProblem? problem;
  final sent = <String>[];
  final used = <SignInWay>[];
  bool deleted = false;
  final _changes = StreamController<Account?>.broadcast(sync: true);

  void _become(Account? account) => _changes.add(current = account);

  void _mayFail() {
    if (problem case final problem?) throw problem;
  }

  @override
  Set<SignInWay> ways = SignInWay.values.toSet();

  @override
  Stream<Account?> get changes => _changes.stream;

  @override
  Future<Account?> restore() async => current;

  @override
  Future<void> sendCode(String email) async {
    _mayFail();
    sent.add(email);
  }

  @override
  Future<void> confirmCode(String email, String code) async {
    if (code != '123456') throw AccountProblem.wrongCode;
    _become(Account(id: '1', email: email));
  }

  @override
  Future<void> signInWith(SignInWay way) async {
    _mayFail();
    used.add(way);
    _become(_reader);
  }

  @override
  Future<void> signOut() async => _become(null);

  @override
  Future<void> delete() async {
    _mayFail();
    deleted = true;
    _become(null);
  }
}

Future<void> _open(
  WidgetTester tester,
  FakeAccounts accounts, {
  Size size = phone,
  double textScale = 1,
}) async {
  final user = UserDatabase.memory();
  addTearDown(user.close);
  await pumpApp(
    tester,
    size: size,
    textScale: textScale,
    user: user,
    overrides: [accountGatewayProvider.overrideWithValue(accounts)],
  );
  await tester.tap(find.bySemanticsLabel('Profile and settings').first);
  await tester.pumpAndSettle();
  await tester.tap(
    find.text(accounts.current == null ? 'Sign in' : 'See your profile'),
  );
  await tester.pumpAndSettle();
}

Future<void> _press(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label));
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('without a service there is no trace of accounts', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.bySemanticsLabel('Profile and settings').first);
    await tester.pumpAndSettle();
    expect(find.text('Text and colours'), findsOneWidget);
    expect(find.text('Sign in'), findsNothing);
  });

  testWidgets('a code by email signs in, and signing out ends it', (
    tester,
  ) async {
    final accounts = FakeAccounts();
    await _open(tester, accounts);
    await tester.enterText(find.byType(TextField), 'not an address');
    await _press(tester, 'Send me a code');
    expect(find.text(AccountProblem.badEmail.words), findsOneWidget);
    expect(accounts.sent, isEmpty);

    await tester.enterText(find.byType(TextField), ' ruth@example.org ');
    await _press(tester, 'Send me a code');
    expect(accounts.sent, ['ruth@example.org']);

    await tester.enterText(find.byType(TextField), '000000');
    await _press(tester, 'Sign in');
    expect(find.text(AccountProblem.wrongCode.words), findsOneWidget);

    await tester.enterText(find.byType(TextField), '123 456');
    await _press(tester, 'Sign in');
    expect(find.text('ruth@example.org'), findsOneWidget);
    expect(find.text('0 of 1189'), findsOneWidget);

    await _press(tester, 'Sign out');
    expect(find.text('Send me a code'), findsOneWidget);
  });

  testWidgets('Google and Apple sign in where the device has them', (
    tester,
  ) async {
    final accounts = FakeAccounts();
    await _open(tester, accounts);
    expect(find.text('Continue with Apple'), findsOneWidget);
    expect(find.bySemanticsLabel('Continue with Google'), findsOneWidget);
    await _press(tester, 'Continue with Google');
    expect(accounts.used, [SignInWay.google]);
    expect(find.text('Ruth'), findsOneWidget);

    await _open(tester, FakeAccounts()..ways = {});
    expect(find.textContaining('Continue with'), findsNothing);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('the Google picture is shown, and a letter while it is missing', (
    tester,
  ) async {
    final photo = Uri.https('lh3.googleusercontent.com', '/a/ruth=s256-c');
    await _open(
      tester,
      FakeAccounts(
        current: Account(id: '1', email: '', name: 'Ruth', photo: photo),
      ),
    );
    final image = tester.widget<Image>(find.byType(Image).last).image;
    expect((image as NetworkImage).url, '$photo');
    // Tests have no connection.
    expect(find.text('R'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('a picture comes from Google only, and sharp enough', () {
    expect(
      SupabaseAccounts.googlePhoto(
        'https://lh3.googleusercontent.com/a/x=s96-c',
      ),
      Uri.parse('https://lh3.googleusercontent.com/a/x=s256-c'),
    );
    for (final other in [
      null,
      7,
      '',
      'http://lh3.googleusercontent.com/a/x',
      'https://example.org/a.png',
      'https://googleusercontent.com.example.org/a.png',
    ]) {
      expect(SupabaseAccounts.googlePhoto(other), isNull);
    }
  });

  testWidgets('no connection is told, and can be tried again', (tester) async {
    final accounts = FakeAccounts()..problem = AccountProblem.offline;
    await _open(tester, accounts);
    await tester.enterText(find.byType(TextField), 'ruth@example.org');
    await _press(tester, 'Send me a code');
    expect(find.text(AccountProblem.offline.words), findsOneWidget);
    accounts.problem = null;
    await _press(tester, 'Send me a code');
    expect(find.text('Enter the code'), findsOneWidget);
  });

  testWidgets('deleting asks first, says what goes, and can be refused', (
    tester,
  ) async {
    final accounts = FakeAccounts(current: _reader);
    await _open(tester, accounts);
    await _press(tester, 'Delete account');
    expect(find.textContaining('cannot be undone'), findsOneWidget);
    await _press(tester, 'Keep my account');
    expect(accounts.deleted, isFalse);

    accounts.problem = AccountProblem.offline;
    await _press(tester, 'Delete account');
    await _press(tester, 'Delete for good');
    expect(find.text(AccountProblem.offline.words), findsOneWidget);
    accounts.problem = null;
    await _press(tester, 'Delete for good');
    expect(accounts.deleted, isTrue);
    expect(find.text('Send me a code'), findsOneWidget);
  });

  for (final signedIn in [true, false]) {
    testWidgets('can be read and reached by everyone, '
        'signed ${signedIn ? 'in' : 'out'}', (tester) async {
      final handle = tester.ensureSemantics();
      final accounts = FakeAccounts(current: signedIn ? _reader : null);
      await _open(tester, accounts);
      expect(find.byType(AccountScreen), findsOneWidget);
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
      await _open(tester, accounts, size: const Size(320, 640), textScale: 2);
      expect(tester.takeException(), isNull);
      await _open(tester, accounts, size: desktop);
      expect(tester.takeException(), isNull);
    });
  }

  test('only lib/backend knows the service', () {
    final wrong = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            !file.path.replaceAll(r'\', '/').startsWith('lib/backend/') &&
            file.readAsStringSync().contains('package:supabase'))
          file.path,
    ];
    expect(wrong, isEmpty);
  });
}
