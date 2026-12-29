import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';

import '../backend/supabase_accounts.dart';

/// Someone who is signed in. The account is the one of all Waves apps.
@immutable
class Account {
  const Account({required this.id, required this.email, this.name});

  final String id;

  /// Empty where Apple or Google kept it back.
  final String email;
  final String? name;

  @override
  bool operator ==(Object other) =>
      other is Account &&
      other.id == id &&
      other.email == email &&
      other.name == name;

  @override
  int get hashCode => Object.hash(id, email, name);
}

/// Ways to sign in besides a code by email.
enum SignInWay { google, apple }

/// Why something about the account did not work, in words for the reader.
enum AccountProblem implements Exception {
  badEmail('That does not look like an email address.'),
  wrongCode('That code is wrong or too old. Check it, or ask for a new one.'),
  tooOften('Too many tries. Wait a minute, then try again.'),
  offline("Waves can't be reached. Check the connection and try again."),
  ownsCompany(
    'You are the only owner of a company in Waves that still has people in it. '
    'Give it another owner in Waves first.',
  ),
  other("That didn't work. Try again later.");

  const AccountProblem(this.words);

  final String words;
}

/// The service that knows the accounts. Every method throws an
/// [AccountProblem] when it fails.
abstract interface class AccountGateway {
  /// What this device and this build can offer.
  Set<SignInWay> get ways;

  /// Whoever was signed in when the app was last open. Needs no connection.
  Future<Account?> restore();

  Stream<Account?> get changes;

  /// Sends six digits by email. A new address gets a new account.
  Future<void> sendCode(String email);

  Future<void> confirmCode(String email, String code);

  /// Does nothing when the reader closes the window of Google or Apple.
  Future<void> signInWith(SignInWay way);

  /// Works without a connection too.
  Future<void> signOut();

  /// Deletes the account and all that Waves keeps with it.
  Future<void> delete();
}

/// Null while the app was built without the address of the service. The app
/// then has no trace of accounts.
final accountGatewayProvider = Provider<AccountGateway?>(
  (ref) => SupabaseAccounts.fromBuild(),
);

/// Who is signed in, or null.
class CurrentAccount extends AsyncNotifier<Account?> {
  @override
  Future<Account?> build() async {
    final gateway = ref.watch(accountGatewayProvider);
    if (gateway == null) return null;
    final changes = gateway.changes.listen(
      (account) => state = AsyncData(account),
    );
    ref.onDispose(changes.cancel);
    return gateway.restore();
  }
}

final accountProvider = AsyncNotifierProvider<CurrentAccount, Account?>(
  CurrentAccount.new,
);
