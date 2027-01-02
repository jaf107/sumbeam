import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:sumbeam/kept/phone_copy_kind.dart';
import 'package:sumbeam/lock/kept_on_phone.dart';
import 'package:sumbeam/money/account.dart';
import 'package:sumbeam/money/changes.dart';
import 'package:sumbeam/money/entry.dart';
import 'package:sumbeam/money/money_store.dart';
import 'package:sumbeam/money/my_money.dart';
import 'package:sumbeam/money/setup_left.dart';
import 'package:sumbeam/money/source.dart';
import 'package:sumbeam/recovery/locked_key.dart';
import 'package:sumbeam/server/email_start.dart';
import 'package:sumbeam/server/real_server.dart';
import 'package:sumbeam/server/server.dart';
import 'package:sumbeam/settings/settings.dart';
import 'package:sumbeam/why/reasons.dart';
import 'package:sumbeam/why/why_message.dart';

import 'small_supabase.dart';

/// Lets the internet go away, or loses only the answers.
class _Internet extends http.BaseClient {
  final _real = http.Client();
  bool isGone = false;
  bool losesAnswers = false;
  final paths = <String>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (isGone) throw http.ClientException('No internet');
    paths.add(request.url.path);
    final answer = await _real.send(request);
    if (losesAnswers) throw http.ClientException('Lost');
    return answer;
  }
}

/// The whole way from signing in to entries, against our real tables and functions.
void main() {
  late SmallSupabase supabase;
  late _Internet internet;
  late KeptWhileOpen kept;
  late CopyWhileOpen copy;
  late MoneyStore store;
  late RealServer server;
  String? signedOutBecause;

  /// The outside pages Sumbeam left for.
  final opened = <Uri>[];

  /// Whether the person really leaves, instead of coming straight back.
  var leaves = false;

  /// What Apple's sign-in window gives back from Google's page, as in the iPhone and Mac apps.
  Map<String, String> Function(Uri address) google = (_) => const {};

  const sms = 'Payment Tk 500.00 to SAMPLE SHOP is successful. Fee Tk 0.00. Balance Tk 1,500.00. TrxID AAA1BBB2CC';

  /// Like opening Sumbeam again: only what the phone keeps is still there.
  void open({Map<String, String> fromOutside = const {}}) {
    store = MoneyStore(MyMoney.forNewPerson(DateTime.utc(2026)));
    server = RealServer(
      supabase.calls(kept: kept, client: internet),
      copy: copy,
      kept: kept,
      openPage: (address) {
        opened.add(address);
        return leaves ? Completer<Map<String, String>>().future : Future.value(google(address));
      },
      openSignIn: (address) {
        opened.add(address);
        return leaves ? Completer<Map<String, String>>().future : Future.value(const {});
      },
      pause: const Duration(milliseconds: 20),
      fromOutside: fromOutside,
    )..follow(store, onSignInEnded: (because) => signedOutBecause = because);
  }

  Future<void> signIn() async {
    await server.checkCode('ann@example.com', '123456');
    store.show(await server.loadMoney());
  }

  /// Goes through Google the way a browser does.
  Future<void> connectGmail() async {
    final answer = await supabase.calls().post('/functions/v1/gmail/start') as Map;
    final state = Uri.parse(answer['url'] as String).queryParameters['state']!;
    open(fromOutside: {'code': 'good-code', 'state': state});
    expect(await server.finishGmail(), GmailAnswer.allowed);
  }

  /// Waits until nothing is on its way to the server.
  Future<void> saved() async => store.show(await server.loadMoney());

  Entry lunch({int amount = 30000}) => Entry(
    id: store.now.newId,
    kind: EntryKind.spent,
    day: store.now.today,
    name: 'Lunch',
    category: 'Food',
    amount: amount,
    account: 'Cash',
  );

  setUp(() async {
    supabase = await SmallSupabase.start();
    internet = _Internet();
    kept = KeptWhileOpen();
    copy = CopyWhileOpen();
    signedOutBecause = null;
    leaves = false;
    google = (_) => const {};
    open();
  });
  tearDown(() => supabase.stop());

  test('someone new starts with cash, and is known the next time', () async {
    expect(server.isSignedIn, isFalse);
    await expectLater(server.checkCode('ann@example.com', '000000'), throwsA(isA<ServerProblem>()));
    expect((await server.checkCode('ann@example.com', '123456')).isNew, isTrue);
    store.show(await server.loadMoney());
    expect(store.now.accounts.single.name, 'Cash');
    expect((await server.checkCode('ann@example.com', '123456')).isNew, isTrue, reason: 'cash alone says nothing');
    store.change(store.now.withAccount(const Account(name: 'Bank', kind: AccountKind.bank, amount: 500000)));
    await saved();
    expect((await server.checkCode('ann@example.com', '123456')).isNew, isFalse);
    open();
    expect(server.isSignedIn, isTrue);
    expect((await server.loadMoney()).accounts.map((a) => a.name), ['Cash', 'Bank']);
  });

  test('signing in with Google, connecting it and taking it away', () async {
    /// Goes to the page Sumbeam opened, and gives back what stands behind our address afterwards.
    Future<Map<String, String>> throughGoogle() async {
      final request = http.Request('GET', opened.removeLast())..followRedirects = false;
      final answer = await http.Client().send(request);
      return Uri.parse(answer.headers['location']!).queryParameters;
    }

    // The phone keeps the secret only while the person is away, so this stops before they are "back".
    leaves = true;
    expect(await server.waysIn(), {SignIn.google, SignIn.email});
    unawaited(server.signInWith(SignIn.google));
    await pumpEventQueue();
    open(fromOutside: await throughGoogle());
    expect((server.isBackFromSignIn, server.isSignedIn), (true, false));
    expect(await server.finishGmail(), isNull);
    expect((await server.finishSignIn())!.isNew, isTrue);
    store.show(await server.loadMoney());
    expect(store.now.settings.signIns.keys, {SignIn.google, SignIn.email});

    await server.disconnect(SignIn.google);
    expect((await server.loadMoney()).settings.signIns, {SignIn.email: 'ann@example.com'});

    unawaited(server.connect(SignIn.google));
    while (opened.isEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    open(fromOutside: await throughGoogle());
    expect(server.isBackFromSignIn, isFalse);
    expect(await server.finishConnecting(), (way: SignIn.google, problem: null));
    expect(await server.finishGmail(), isNull);
    expect((await server.loadMoney()).settings.signIns.keys, contains(SignIn.google));
  });

  test('Gmail fills in the accounts and entries while the person goes on', () async {
    await signIn();
    await connectGmail();
    var wasUpdating = false;
    final sizes = <int>{};
    store.addListener(() {
      wasUpdating = wasUpdating || store.isUpdating;
      sizes.add(store.now.entries.length);
    });
    store.show(await server.loadMoney());
    expect(await server.catchUp(isFirst: true), isTrue);
    expect((wasUpdating, store.isUpdating), (true, false));
    expect(sizes.length, greaterThan(2), reason: 'entries show while the rest is still being read');
    expect(store.now.accounts.map((a) => (a.name, a.isCard)), [('Cash', false), ('Bank-a card', true)]);
    expect(store.now.entries, hasLength(150));
    expect(store.now.sourceOf(SourceKind.gmail).isWorking, isTrue);
    // The app shows them right away the next time.
    open();
    expect((await server.loadMoney()).entries, hasLength(150));
  });

  test('going further back reads the older emails once, and keeps the ones that are there', () async {
    await signIn();
    await connectGmail();
    store.show(await server.loadMoney());
    await server.catchUp(isFirst: true);
    final year = StartChoice.year.from(store.now.today)!;
    expect((await server.emailStart())!.choice, StartChoice.quarter);
    expect(await server.olderEmails(StartChoice.year, year), 0);
    // Someone who had started with this month only.
    await supabase.sql("update public.gmail_connections set covered_from = now() - interval '10 days'");
    await supabase.sql("delete from public.messages where received_at < now() - interval '10 days'");
    final older = await server.olderEmails(StartChoice.year, year);
    expect(older, greaterThan(100));
    final start = await server.readEmailsFrom(StartChoice.year, year);
    expect((start.total, start.left, start.day), (older, older, year));
    expect(await server.catchUp(), isTrue);
    expect(store.now.entries, hasLength(150));
    final done = (await server.emailStart())!;
    expect((done.left, done.isReading), (0, false));
  });

  test('merging and editing accounts moves their entries on the server too', () async {
    await signIn();
    await connectGmail();
    store.show(await server.loadMoney());
    await server.catchUp(isFirst: true);
    store.change(store.now.withAccount(const Account(name: 'My card', kind: AccountKind.card, amount: null)));
    final (found, mine) = (store.now.accountCalled('Bank-a card')!, store.now.accountCalled('My card')!);
    expect(found.endingText, 'Ending 3333');
    store.change(store.now.withMerged(found, into: mine));
    await saved();
    expect(store.now.accounts.map((a) => a.name), ['Cash', 'My card']);
    expect(store.now.accountCalled('My card')!.endingText, 'Ending 3333');
    expect(store.now.entries.map((e) => e.account).toSet(), {'My card'});
    expect(store.now.entries, hasLength(150));
    expect(store.now.accountCalled('My card')!.amount, isNull, reason: 'a card’s limit is never the person’s money');

    store.change(store.now.withEdited(store.now.accountCalled('My card')!, name: 'Debit', kind: AccountKind.bank));
    await saved();
    expect(store.now.accountCalled('Debit')!.amount, isNotNull, reason: 'now the emails say what is in it');
    expect(store.now.accountCalled('Debit')!.firstName, 'My card');
    expect(store.now.entries, hasLength(150));

    // Long after the merge, when Undo is gone.
    final whole = store.now.accountCalled('Debit')!;
    expect([for (final part in whole.parts) (part.name, part.found.emails)], [('Debit', 0), ('Bank-a card', 150)]);
    store.change(store.now.withSeparated(whole, whole.merged.single));
    await saved();
    expect(store.now.accounts.map((a) => a.name), containsAll(['Cash', 'Debit', 'Bank-a card']));
    expect(store.now.entries.map((e) => e.account).toSet(), {'Bank-a card'});
    expect(store.now.entries, hasLength(150));
    expect(store.now.accountCalled('Debit')!.merged, isEmpty);
  });

  test('an account and an entry show the email they were read from', () async {
    await signIn();
    await connectGmail();
    store.show(await server.loadMoney());
    await server.catchUp(isFirst: true);
    final (entry, card) = (store.now.entries.first, store.now.accountCalled('Bank-a card')!);
    expect(card.found.messages.length, 150);
    final message = await server.why(entry.messages.single);
    for (final piece in message.pieces) {
      expect(message.text!.substring(piece.start!, piece.end), piece.words);
    }
    final reasons = whyAccount(message, card, card);
    expect(reasons.fromSender!.words.toLowerCase(), 'bank-a');
    expect(reasons.inText.map((r) => r.piece.what), [PieceKind.card, PieceKind.account]);
    expect(
      whyEntry(message, store.now).inText.map((r) => r.why),
      containsAll([
        'The amount',
        'The day',
        'The shop or person',
        'Why it was read as spending',
        'Why it’s on Bank-a card',
      ]),
    );
  });

  test('an amount typed while the emails are read is kept', () async {
    await signIn();
    await connectGmail();
    store.show(await server.loadMoney());
    final reading = server.catchUp(isFirst: true);
    while (store.now.entries.isEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    store.change(store.now.withAmount('Cash', 50000));
    await reading;
    await saved();
    expect(store.now.accountCalled('Cash')!.amount, 50000);
    expect(store.now.entries, hasLength(150));
  });

  test('an account found later is only added by the person', () async {
    await signIn();
    await connectGmail();
    store.show(await server.loadMoney());
    await server.catchUp();
    expect(store.now.accounts.map((a) => a.name), ['Cash']);
    expect((store.now.openQuestions.length, store.now.accountsToCheck.length), (0, 2));
    store.change(store.now.withChecked(store.now.accountsToCheck.last, 70000));
    await saved();
    expect(store.now.accountsToCheck.single.account.name, 'Cash');
    expect(store.now.accountCalled('Bank-a card')!.amount, 70000);
    expect(store.now.entries, hasLength(150));
  });

  test('the iPhone and Mac apps connect Gmail in Apple’s sign-in window', () async {
    await signIn();
    google = (address) => {'code': 'good-code', 'state': address.queryParameters['state']!};
    expect(await server.connectGmail(), GmailAnswer.allowed);
    expect(opened.single.queryParameters['state'], startsWith('app-'));
    google = (_) => const {};
    expect(await server.connectGmail(), GmailAnswer.refused);
  });

  test('coming back from Google without permission, or twice, connects nothing', () async {
    await signIn();
    open(fromOutside: {'error': 'access_denied', 'state': 'any'});
    expect(await server.finishGmail(), GmailAnswer.refused);
    expect(await server.finishGmail(), isNull);
    open(fromOutside: {'code': 'good-code', 'state': 'made up by someone else'});
    expect(await server.finishGmail(), GmailAnswer.refused);
    expect(await supabase.sql('select 1 as one from public.gmail_connections'), isEmpty);
  });

  test('disconnecting Gmail gives the access back, and stopping SMS ends the key', () async {
    await signIn();
    await connectGmail();
    await server.newSmsKey();
    store.show(await server.loadMoney());
    store.change(store.now.withSource(SourceKind.sms, SourceState.working));
    store.change(store.now.withSource(SourceKind.gmail, SourceState.turnedOff));
    store.change(store.now.withSource(SourceKind.sms, SourceState.turnedOff));
    await saved();
    expect(await supabase.sql('select 1 as one from public.gmail_connections'), isEmpty);
    expect(await supabase.sql('select 1 as one from public.sms_keys'), isEmpty);
    expect(store.now.sourceOf(SourceKind.gmail).state, SourceState.turnedOff);
  });

  test('a pasted SMS adds its account and entry, and anything else adds nothing', () async {
    await signIn();
    expect(await server.readPasted('See you at 5'), isNull);
    final account = (await server.readPasted(sms))!;
    expect(store.now.accounts.map((a) => a.name), ['Cash', account.name]);
    expect((store.now.entries.single.amount, store.now.entries.single.account), (50000, account.name));
    store.change(store.now.withSmsFrom(account));
    await saved();
    expect(store.now.accountCalled(account.name)!.amount, 150000);
    expect(store.now.sourceOf(SourceKind.sms).isWorking, isTrue);
    // The same one again changes nothing.
    expect((await server.readPasted(sms))!.name, account.name);
    expect(store.now.entries, hasLength(1));
  });

  test('the first SMS from the Shortcut is noticed', () async {
    await signIn();
    final key = await server.newSmsKey();
    final waiting = server.firstSms();
    await http.post(
      Uri.parse('${supabase.address}/functions/v1/sms/add'),
      headers: {'authorization': 'Bearer $key', 'content-type': 'application/json'},
      body: '{"text": "$sms", "sender": "SamplePay"}',
    );
    expect((await waiting)!.name, 'SamplePay');
    expect(store.now.entries.single.name, 'Sample Shop');
    expect(await server.hadOldShortcut(), isTrue);
  });

  group('without internet', () {
    /// Cash with 1,000 taka, and the tabs open.
    Future<void> start() async {
      await signIn();
      store.change(store.now.withAmount('Cash', 100000));
      await saved();
      await server.catchUp();
      internet.isGone = true;
    }

    Future<void> until(bool Function() isSo) async {
      for (var i = 0; !isSo(); i++) {
        if (i > 200) fail('It never happened. The last notice: ${store.notice}');
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    }

    int? cash() => store.now.accountCalled('Cash')!.amount;

    test('new entries are kept, can be changed, and are saved later', () async {
      await start();
      store.change(store.now.withEntry(lunch()), notice: 'Added');
      await until(() => store.notice!.startsWith('Kept on this phone'));
      store.change(store.now.withEntry(lunch(amount: 20000)));
      final second = store.now.entries.last;
      store.change(store.now.withChanged(second, second.copyWith(amount: 25000, category: 'Health')));
      expect(cash(), 45000);
      await expectLater(server.signOut(), throwsA(ServerProblem.noInternet));
      expect(server.isSignedIn, isTrue, reason: 'signing out would lose them');
      internet.isGone = false;
      await until(() => store.notice == 'Everything is saved now');
      await saved();
      expect({for (final e in store.now.entries) (e.amount, e.category)}, {(30000, 'Food'), (25000, 'Health')});
      expect(cash(), 45000);
    });

    test('they are still there after closing Sumbeam', () async {
      await start();
      store.change(store.now.withEntry(lunch()));
      await until(() => store.notice != null);
      final before = store;
      open();
      expect(before.now.entries, hasLength(1));
      store.show(await server.open());
      expect((store.now.entries.single.name, cash()), ('Lunch', 70000));
      await server.catchUp();
      expect(store.now.entries, hasLength(1));
      internet.isGone = false;
      await until(() => store.notice == 'Everything is saved now');
      await saved();
      expect((store.now.entries.length, cash()), (1, 70000));
    });

    test('an entry deleted again is not saved', () async {
      await start();
      final before = store.now;
      store.change(store.now.withEntry(lunch()), notice: 'Added');
      store.undo();
      expect(store.now, same(before));
      internet.isGone = false;
      await until(() => store.notice == 'Everything is saved now' || store.now != before);
      await saved();
      expect((store.now.entries.length, cash()), (0, 100000));
    });

    test('anything else goes back, and says why, while new entries stay', () async {
      await start();
      store.change(store.now.withEntry(lunch()));
      store.change(store.now.withAmount('Cash', 5));
      await until(() => store.notice?.startsWith('That needs internet') ?? false);
      expect((store.now.entries.length, cash()), (1, 70000));
      // The same once it is known that there is no internet.
      store.clearNotice();
      store.change(store.now.withAccount(const Account(name: 'Bank', kind: AccountKind.bank, amount: 1)));
      store.say('Bank added');
      await until(() => store.notice?.startsWith('That needs internet') ?? false);
      expect(store.now.accounts, hasLength(1));
      internet.isGone = false;
      await until(() => store.notice == 'Everything is saved now');
      await saved();
      expect((store.now.entries.length, cash(), store.now.accounts.length), (1, 70000, 1));
    });

    test('an entry whose answer got lost is not added twice, and its later change counts', () async {
      await start();
      internet
        ..isGone = false
        ..losesAnswers = true;
      store.change(store.now.withEntry(lunch()));
      await until(() => store.notice != null);
      final entry = store.now.entries.single;
      store.change(store.now.withChanged(entry, entry.copyWith(amount: 10000)));
      internet.losesAnswers = false;
      await until(() => store.notice == 'Everything is saved now');
      await saved();
      expect((store.now.entries.single.amount, cash()), (10000, 90000));
    });

    test('signing out takes the copy off the phone', () async {
      await start();
      expect(await copy.read('money'), isNotNull);
      internet.isGone = false;
      await server.signOut();
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(await copy.read('money'), isNull);
    });
  });

  test('a change the server refuses is taken back, and the person hears about it', () async {
    await signIn();
    await supabase.sql("alter table public.entries add constraint no_lunch check (party <> 'Lunch')");
    store.change(store.now.withEntry(lunch()));
    while (store.notice == null) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(store.notice, 'That couldn’t be saved, so it’s back to how it was.');
    expect(store.now.entries, isEmpty);
    // The next change works as usual.
    store.change(store.now.withAmount('Cash', 5000));
    await saved();
    expect(store.now.accountCalled('Cash')!.amount, 5000);
  });

  test('new entries don’t replace what the person is changing right now', () async {
    await signIn();
    final catchingUp = server.catchUp();
    await pumpEventQueue();
    store.change(store.now.withAmount('Cash', 7000), notice: 'Changed');
    await catchingUp;
    expect((store.now.accountCalled('Cash')!.amount, store.canUndo), (7000, true));
    store.undo();
    await saved();
    expect(store.now.accountCalled('Cash')!.amount, isNull);
  });

  test('signing out forgets the person, even without internet when the passcode was wrong', () async {
    await signIn();
    internet.isGone = true;
    await expectLater(server.signOut(evenIfUnsaved: true), throwsA(isA<ServerProblem>()));
    expect(server.isSignedIn, isFalse);
    await server.catchUp();
    expect(signedOutBecause, isNotNull);
  });

  test('a lost phone can be signed out', () async {
    await signIn();
    final phones = await server.phones();
    expect(phones.map((phone) => (phone.name, phone.isThis)), [('iPhone', true), ('Mac', false)]);
    await server.signOutPhone(phones.last.id);
    expect((await server.phones()).map((phone) => phone.name), ['iPhone']);
  });

  test('the locked data key is kept on the server, and a new way back in replaces it', () async {
    await signIn();
    final key = newDataKey();
    await server.keepWayBack(await lockKey(key, WayBack.paper, List.filled(20, 7)));
    await server.keepWayBack(await lockKey(key, WayBack.passcode, 'a long passcode'.codeUnits, memory: 8));
    final kept = await supabase.sql("select locked->>'way' as way from public.locked_keys");
    expect(kept, [
      {'way': 'passcode'},
    ]);
  });

  test('deleting the account leaves nothing', () async {
    await signIn();
    await connectGmail();
    final email = await server.sendDeleteCode();
    expect(email, 'ann@example.com');
    await expectLater(server.deleteAccount(email, '000000'), throwsA(isA<ServerProblem>()));
    expect(await supabase.sql('select 1 as one from public.accounts'), isNotEmpty);
    await server.deleteAccount(email, '123456');
    expect(server.isSignedIn, isFalse);
    expect(await supabase.sql('select 1 as one from public.accounts'), isEmpty);
  });
}
