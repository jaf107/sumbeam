import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:sumbeam/lock/kept_on_phone.dart';
import 'package:sumbeam/money/account.dart';
import 'package:sumbeam/money/changes.dart';
import 'package:sumbeam/money/entry.dart';
import 'package:sumbeam/money/money_store.dart';
import 'package:sumbeam/money/my_money.dart';
import 'package:sumbeam/money/source.dart';
import 'package:sumbeam/server/real_server.dart';
import 'package:sumbeam/server/server.dart';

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
  late MoneyStore store;
  late RealServer server;
  String? signedOutBecause;

  const sms = 'Payment Tk 500.00 to SAMPLE SHOP is successful. Fee Tk 0.00. Balance Tk 1,500.00. TrxID AAA1BBB2CC';

  /// Like opening Sumbeam again: only what the phone keeps is still there.
  void open({Map<String, String> fromGoogle = const {}}) {
    store = MoneyStore(MyMoney.forNewPerson(DateTime.utc(2026)));
    server = RealServer(
      supabase.calls(kept: kept, client: internet),
      pause: const Duration(milliseconds: 20),
      fromGoogle: fromGoogle,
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
    open(fromGoogle: {'code': 'good-code', 'state': state});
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
    supabase = await SmallSupabase.start(8764);
    internet = _Internet();
    kept = KeptWhileOpen();
    signedOutBecause = null;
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

  test('Gmail fills in the accounts and entries, and reading goes on where it stopped', () async {
    await signIn();
    await connectGmail();
    final progress = await server.readEmails().toList();
    expect((progress.first.found, progress.last.found, progress.last.share), (0, 150, 1));
    expect([for (final p in progress) p.share], orderedEquals([...progress.map((p) => p.share)]..sort()));
    store.show(await server.loadMoney(addFound: true));
    expect(store.now.accounts.map((a) => (a.name, a.isCard)), [('Cash', false), ('Bank-a card', true)]);
    expect(store.now.entries, hasLength(150));
    expect(store.now.sourceOf(SourceKind.gmail).isWorking, isTrue);
    // The app shows them right away the next time.
    open();
    expect((await server.loadMoney()).entries, hasLength(150));
  });

  test('coming back from Google without permission, or twice, connects nothing', () async {
    await signIn();
    open(fromGoogle: {'error': 'access_denied', 'state': 'any'});
    expect(await server.finishGmail(), GmailAnswer.refused);
    expect(await server.finishGmail(), isNull);
    open(fromGoogle: {'code': 'good-code', 'state': 'made up by someone else'});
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
    expect(store.now.entries.single.name, 'SAMPLE SHOP');
  });

  test('without internet, changes wait and are saved in order afterwards', () async {
    await signIn();
    store.change(store.now.withAmount('Cash', 100000));
    await saved();
    internet.isGone = true;
    store.change(store.now.withEntry(lunch()));
    store.change(store.now.withEntry(lunch(amount: 20000)));
    await pumpEventQueue();
    expect(store.notice, 'Not saved yet. Keep Sumbeam open until you have internet.');
    await expectLater(server.signOut(), throwsA(ServerProblem.noInternet));
    expect(server.isSignedIn, isTrue, reason: 'signing out would lose them');
    await server.catchUp();
    expect(store.now.entries, hasLength(2), reason: 'nothing on the screen goes away');
    internet.isGone = false;
    await saved();
    expect(store.now.entries, hasLength(2));
    expect(store.now.accountCalled('Cash')!.amount, 50000);
  });

  test('an answer lost on the way doesn’t save anything twice', () async {
    await signIn();
    store.change(store.now.withAmount('Cash', 100000));
    await saved();
    internet.losesAnswers = true;
    store.change(store.now.withEntry(lunch()));
    while (store.notice == null) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    internet.losesAnswers = false;
    await saved();
    expect((store.now.entries.length, store.now.accountCalled('Cash')!.amount), (1, 70000));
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

  test('deleting the account leaves nothing', () async {
    await signIn();
    await connectGmail();
    await server.deleteAccount();
    expect(server.isSignedIn, isFalse);
    expect(await supabase.sql('select 1 as one from public.accounts'), isEmpty);
  });
}
