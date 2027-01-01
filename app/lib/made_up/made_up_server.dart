import 'package:flutter/foundation.dart';

import '../kept/move_step.dart';
import '../money/account.dart';
import '../money/changes.dart';
import '../money/days.dart';
import '../money/entry.dart';
import '../money/money_store.dart';
import '../money/my_money.dart';
import '../recovery/locked_key.dart';
import '../recovery/paper_key.dart';
import '../sync/hand_over.dart';
import '../server/email_start.dart';
import '../server/server.dart';
import '../settings/settings.dart';
import '../settings/signed_in_phone.dart';
import '../why/why_message.dart';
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

  late MoneyStore _store;
  bool _hasRead = false;

  static final _smsAccount = december.accountCalled('bKash')!;

  @override
  bool get isSignedIn => false;

  @override
  bool isGuest = false;

  @override
  bool get mayStartAsGuest => !kIsWeb;

  @override
  Future<void> startAsGuest() async => isGuest = true;

  @override
  void follow(MoneyStore store, {required void Function(String because) onSignInEnded}) => _store = store;

  @override
  Future<Set<SignIn>> waysIn() async => SignIn.values.toSet();

  @override
  Future<void> sendCode(String email, {bool forThisAccount = false}) async {}

  @override
  Future<SignedIn> checkCode(String email, String code, {bool forThisAccount = false}) async {
    if (code != '123456') throw const ServerProblem('That code isn’t right. Use the one in the newest email.');
    isGuest = false;
    return email.startsWith('back') ? const SignedIn(isNew: false, hasGmail: true) : const SignedIn(isNew: true);
  }

  @override
  Future<SignedIn?> signInWith(SignIn way) async {
    // A guest who adds an account keeps their entries, so the account isn't new to them.
    final wasGuest = isGuest;
    isGuest = false;
    return SignedIn(isNew: !wasGuest);
  }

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
  Future<GmailAnswer> connectGmail({StartChoice? start}) async {
    if (start != null) _start = EmailStart(start, start.from(december.today)!, checkedAt: _checkedAt);
    return GmailAnswer.allowed;
  }

  /// 2:40 pm in Dhaka on the invented day.
  static final _checkedAt = december.today.add(const Duration(hours: 8, minutes: 40));
  var _start = EmailStart(StartChoice.quarter, StartChoice.quarter.from(december.today)!, checkedAt: _checkedAt);

  @override
  Future<EmailStart?> emailStart() async {
    final start = _start;
    if (start.isReading) {
      final left = start.left > 300 ? start.left - 300 : 0;
      _start = EmailStart(
        start.choice,
        start.day,
        checkedAt: _checkedAt,
        total: start.total,
        left: left,
        added: 220,
        waiting: 3,
      );
    }
    return _start;
  }

  /// About two older emails a day, beyond the first 90 days.
  @override
  Future<int> olderEmails(StartChoice choice, DateTime day) async =>
      _start.total > 0 ? 0 : (december.today.difference(day).inDays - 90).clamp(0, 1100) * 2;

  @override
  Future<EmailStart> readEmailsFrom(StartChoice choice, DateTime day) async {
    final older = await olderEmails(choice, day);
    return _start = EmailStart(choice, day, checkedAt: _checkedAt, total: older, left: older);
  }

  /// The invented Gmail was checked a little before "now", and reading again finds nothing new.
  @override
  Future<EmailStart> readAgain(DateTime day) async => _start;

  @override
  Future<GmailAnswer?> finishGmail() async => null;

  @override
  Future<String> newSmsKey() async => 'made-up-key';

  @override
  Future<bool> hadOldShortcut() async => false;

  @override
  Future<Account?> firstSms() async {
    await Future<void>.delayed(speed * 20);
    return _smsAccount;
  }

  @override
  Future<Account?> readPasted(String sms) async => RegExp(r'\d').hasMatch(sms) ? _smsAccount : null;

  @override
  Future<bool> catchUp({bool isFirst = false}) async {
    if (!isFirst || _hasRead) return true;
    _hasRead = true;
    _store.isUpdating = true;
    await Future<void>.delayed(speed * 20);
    final (now, read) = (_store.now, _fromEmails);
    // What the person did meanwhile stays.
    final own = {
      for (final account in now.accounts)
        if (account.amount != null || read.accountCalled(account.name) == null) account.name: account,
    };
    final accounts = [for (final account in read.accounts) own.remove(account.name) ?? account, ...own.values];
    _store
      ..show(read.copyWith(accounts: accounts, settings: now.settings))
      ..isUpdating = false;
    return true;
  }

  @override
  Future<MyMoney> open() => loadMoney();

  // Invented data has no bill files.
  @override
  Future<bool> openBills(String card, String password) async => false;

  @override
  Future<void> forgetBillPassword(String card) async {}

  @override
  Future<({Uint8List pdf, String? password})?> statementPdf(String statement) async => null;

  @override
  Future<WhyMessage> why(String message) async => message == 'm2'
      ? WhyMessage(
          isSms: false,
          sender: 'alerts@bracbank.example',
          receivedAt: DateTime.utc(2026, 8, 3, 19, 42),
          pieces: const [Piece(PieceKind.amount, 'BDT 2,450.00'), Piece(PieceKind.shop, 'Corner Bakery')],
          gmailLink:
              'https://mail.google.com/mail/?authuser=you%40example.com#search/rfc822msgid:made-up%40mail.example',
        )
      : WhyMessage(
          isSms: false,
          sender: 'alerts@bracbank.example',
          receivedAt: DateTime.utc(2026, 12, 24, 14, 14),
          text: 'BDT 1,250.00 was spent at Sample Store using your card ***1111 on 24 December.',
          pieces: const [
            Piece(PieceKind.amount, 'BDT 1,250.00', start: 0, end: 12),
            Piece(PieceKind.kind, 'spent', says: 'spend', start: 17, end: 22),
            Piece(PieceKind.shop, 'Sample Store', start: 26, end: 38),
            Piece(PieceKind.card, 'card', start: 50, end: 54),
            Piece(PieceKind.account, '***1111', start: 55, end: 62),
            Piece(PieceKind.date, '24 December', start: 66, end: 77),
          ],
        );

  @override
  Future<List<SignedInPhone>> phones() async => [..._phones];

  @override
  Future<void> signOutPhone(String id) async => _phones.removeWhere((phone) => phone.id == id);

  @override
  Future<void> signOut({bool evenIfUnsaved = false}) async => isGuest = false;

  @override
  Future<void> keepWayBack(LockedKey locked) async {}

  var _isSyncing = false;

  @override
  Future<bool> isSyncing() async => _isSyncing;

  @override
  Future<void> syncAcrossDevices({required bool on}) async => _isSyncing = on;

  @override
  Future<void> stopSyncEverywhere() async => _isSyncing = false;

  @override
  Future<Map<String, Object?>> backUp() async => const {'made up': true};

  /// Like a new phone until a backup is opened.
  var _isEmpty = true;

  @override
  Future<bool> keepsNothing() async => _isEmpty;

  @override
  Future<void> bringBack(Map<String, Object?> backup) async {
    isGuest = true;
    _isEmpty = false;
  }

  @override
  Future<bool> needsAdding() async => false;

  @override
  Future<bool> tookKey(NewDevice device) async => false;

  @override
  Future<void> addDevice(AddRequest request) async {}

  /// The invented recovery key that opens the invented data on a "new device".
  static const paperKey = 'K7QM 2XWD 9PRT 4HNV 6BCF 8JSA 3EGY 5ZQK';

  @override
  Future<LockedKey?> lockedWayBack() => lockKey(newDataKey(), WayBack.paper, readPaperKey(paperKey)!);

  @override
  Future<void> useDataKey(List<int> dataKey) async => _isSyncing = true;

  var _movedHere = false;

  @override
  Future<bool> canMoveHere() async => !_movedHere;

  @override
  Future<({int entries, int accounts})?> moveHere({
    void Function(MovePart part)? onPart,
    bool Function()? isCancelled,
  }) async {
    for (final part in MovePart.values) {
      onPart?.call(part);
      await Future<void>.delayed(Duration.zero);
    }
    if (isCancelled?.call() ?? false) return null;
    _movedHere = true;
    return (entries: 347, accounts: 9);
  }

  @override
  Future<String> sendDeleteCode() async => 'sam@example.com';

  @override
  Future<void> deleteAccount(String email, String code) async {
    if (code != '123456') throw const ServerProblem('That code isn’t right. Use the one in the newest email.');
  }

  @override
  Future<MyMoney> loadMoney() async => _fromEmails;

  /// What the emails told: everything but bKash, and no amount for the card whose emails never say it.
  static MyMoney get _fromEmails {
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
