import '../money/account.dart';
import '../money/changes.dart';
import '../money/days.dart';
import '../money/entry.dart';
import '../money/money_store.dart';
import '../money/my_money.dart';
import '../server/server.dart';
import '../settings/settings.dart';
import '../settings/signed_in_phone.dart';
import 'december.dart';

/// Answers like our server would, with the invented December. No internet is used and nothing is saved.
///
/// The code is always 123456. An email that starts with "back" belongs to someone who used Sumbeam before.
class MadeUpServer implements Server {
  MadeUpServer({this.speed = const Duration(milliseconds: 120)});

  /// How long one step of reading takes.
  final Duration speed;

  final _phones = [
    SignedInPhone(id: '1', name: 'iPhone', lastUsed: december.today, isThis: true),
    SignedInPhone(id: '2', name: 'Mac', lastUsed: december.today.plusDays(-6)),
  ];

  static final _smsAccount = december.accountCalled('bKash')!;

  @override
  bool get isSignedIn => false;

  @override
  void follow(MoneyStore store, {required void Function(String because) onSignInEnded}) {}

  @override
  Future<Set<SignIn>> waysIn() async => SignIn.values.toSet();

  @override
  Future<void> sendCode(String email, {bool forThisAccount = false}) async {}

  @override
  Future<SignedIn> checkCode(String email, String code, {bool forThisAccount = false}) async {
    if (code != '123456') throw const ServerProblem('That code isn’t right. Use the one in the newest email.');
    return email.startsWith('back') ? const SignedIn(isNew: false, hasGmail: true) : const SignedIn(isNew: true);
  }

  @override
  Future<SignedIn?> signInWith(SignIn way) async => const SignedIn(isNew: true);

  @override
  bool get isBackFromSignIn => false;

  @override
  Future<SignedIn?> finishSignIn() async => null;

  @override
  Future<bool> connect(SignIn way) async => true;

  @override
  Future<({SignIn way, String? problem})?> finishConnecting() async => null;

  @override
  Future<void> disconnect(SignIn way) async {}

  @override
  Future<GmailAnswer> connectGmail() async => GmailAnswer.allowed;

  @override
  Future<GmailAnswer?> finishGmail() async => null;

  @override
  Stream<EmailProgress> readEmails() async* {
    const steps = 20;
    for (var step = 1; step <= steps; step++) {
      await Future<void>.delayed(speed);
      yield EmailProgress(
        found: december.entries.length * step ~/ steps,
        upTo: december.today.plusDays(-90 + 90 * step ~/ steps),
        share: step / steps,
      );
    }
  }

  @override
  Future<String> newSmsKey() async => 'made-up-key';

  @override
  Future<Account?> firstSms() async {
    await Future<void>.delayed(speed * 20);
    return _smsAccount;
  }

  @override
  Future<Account?> readPasted(String sms) async => RegExp(r'\d').hasMatch(sms) ? _smsAccount : null;

  @override
  Future<void> catchUp() async {}

  @override
  Future<MyMoney> open() => loadMoney();

  @override
  Future<List<SignedInPhone>> phones() async => [..._phones];

  @override
  Future<void> signOutPhone(String id) async => _phones.removeWhere((phone) => phone.id == id);

  @override
  Future<void> signOut({bool evenIfUnsaved = false}) async {}

  @override
  Future<void> deleteAccount() async {}

  /// What the emails told: everything but bKash, and no amount for the card whose emails never say it.
  @override
  Future<MyMoney> loadMoney({bool addFound = false}) async {
    final fromEmails = december.withoutAccount(_smsAccount.name);
    return fromEmails.copyWith(
      entries: [...fromEmails.entries.where((e) => e.account != _smsAccount.name || e.kind == EntryKind.moved)],
      sources: [...fromEmails.sources.where((s) => s.kind.name == 'Gmail')],
      accounts: [
        for (final account in fromEmails.accounts)
          if (account.kind == AccountKind.cash || account.name == 'EBL card')
            Account(name: account.name, kind: account.kind, amount: null, updatedBy: account.updatedBy)
          else
            account,
      ],
    );
  }
}
