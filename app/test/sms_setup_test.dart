import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/made_up/december.dart';
import 'package:sumbeam/made_up/made_up_server.dart';
import 'package:sumbeam/money/account.dart';
import 'package:sumbeam/money/money_store.dart';
import 'package:sumbeam/money/my_money.dart';
import 'package:sumbeam/money/source.dart';
import 'package:sumbeam/setup/setup_page.dart';
import 'package:sumbeam/shared/big_button.dart';

import 'support.dart';

/// Says whether the old Shortcut was used, and lets the test say when an SMS arrives.
class _SmsServer extends MadeUpServer {
  _SmsServer({this.hadOld = false}) : super(speed: Duration.zero);

  final bool hadOld;
  final sms = Completer<Account?>();

  @override
  Future<bool> hadOldShortcut() async => hadOld;

  @override
  Future<Account?> firstSms() => sms.future;
}

/// SMS not set up yet, and Gmail as given.
MyMoney _data(SourceState gmail) => december.copyWith(
  sources: [
    Source(kind: SourceKind.gmail, state: gmail, latest: 'today'),
    const Source(kind: SourceKind.sms, state: SourceState.notSetUp),
  ],
);

Future<_SmsServer> _open(WidgetTester tester, {bool hadOld = false, bool gmail = true}) async {
  final server = _SmsServer(hadOld: hadOld);
  await openApp(tester, server: server, data: _data(gmail ? SourceState.working : SourceState.turnedOff));
  await tap(tester, 'Settings and your account');
  await tap(tester, RegExp('^Email and SMS'));
  await tap(tester, RegExp('SMS, Not set up yet'));
  await tap(tester, 'Set it up');
  return server;
}

/// On the page and not kept hidden behind another state.
Finder _shown(String text) => find.text(text).hitTestable();

BigButton _bigButton(WidgetTester tester, String name) =>
    tester.widget(find.byWidgetPredicate((w) => w is BigButton && w.name == name));

void main() {
  setUpAll(loadFonts);
  final copied = <Object?>[];
  setUp(() {
    copied.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') copied.add((call.arguments as Map)['text']);
        return null;
      },
    );
  });

  testWidgets('with Gmail, the steps show, and Copy copies the exact words', (tester) async {
    await _open(tester);
    expect(find.text('Send bank SMS to your Gmail'), findsOneWidget);
    expect(_shown('Open Shortcuts, then Automation, then Message.'), findsOneWidget);
    expect(_shown('Connect Gmail first'), findsNothing);
    expect(find.byType(ProblemLine), findsNothing, reason: 'the old Shortcut was never used');
    await tap(tester, 'Copy Tk');
    await tap(tester, 'Copy Sumbeam SMS');
    expect(copied, ['Tk', 'Sumbeam SMS']);
    expect(_bigButton(tester, 'Done, wait for one').onTap, isNotNull);
  });

  testWidgets('someone who used the old Shortcut is told to delete it', (tester) async {
    await _open(tester, hadOld: true);
    expect(find.text('Delete the old “Send to Sumbeam” automation, or each SMS comes twice.'), findsOneWidget);
  });

  testWidgets('without Gmail, the steps wait until Gmail is connected', (tester) async {
    await _open(tester, gmail: false);
    expect(_shown('Connect Gmail first'), findsOneWidget);
    expect(_shown('Open Shortcuts, then Automation, then Message.'), findsNothing);
    expect(_bigButton(tester, 'Done, wait for one').onTap, isNull);
    await tap(tester, 'Connect Gmail');
    expect(_shown('Open Shortcuts, then Automation, then Message.'), findsOneWidget);
    expect(_bigButton(tester, 'Done, wait for one').onTap, isNotNull);
  });

  testWidgets('while waiting, Nothing arrived becomes the main button after 3 minutes', (tester) async {
    final server = await _open(tester);
    await tap(tester, 'Done, wait for one');
    expect(button(RegExp('^Waiting for your next bank SMS')), findsOneWidget);
    expect(_bigButton(tester, 'Nothing arrived').isMain, isFalse);
    await tester.pump(const Duration(minutes: 3));
    expect(_bigButton(tester, 'Nothing arrived').isMain, isTrue);
    await tap(tester, 'Nothing arrived');
    expect(find.text('Let’s find what’s missing'), findsOneWidget);
    server.sms.complete(null);
  });

  testWidgets('an SMS that arrives shows with its account, and SMS then works', (tester) async {
    final server = await _open(tester);
    await tap(tester, 'Done, wait for one');
    server.sms.complete(december.accountCalled('bKash'));
    await tester.pumpAndSettle();
    expect(button(RegExp(r'^bKash SMS arrived, \d{1,2}:\d\d [ap]m')), findsOneWidget);
    await tap(tester, 'Continue');
    expect(words('bKash is connected'), findsOneWidget);
    final money = MoneyScope.read(tester.element(find.byType(Navigator).first)).now;
    expect(money.sourceOf(SourceKind.sms).state, SourceState.working);
  });
}
