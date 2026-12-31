import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/lock/kept_on_phone.dart';
import 'package:sumbeam/lock/lock.dart';
import 'package:sumbeam/look/words.dart';
import 'package:sumbeam/made_up/made_up_server.dart';
import 'package:sumbeam/setup/device_kind.dart';
import 'package:sumbeam/shared/detail_page.dart';
import 'package:sumbeam/shared/open_page.dart';
import 'package:sumbeam/sync/sync_row.dart';

import 'support.dart';

/// Guest mode (P3): starting without an account, and adding one later.
void main() {
  setUpAll(loadFonts);

  MadeUpServer guest() => MadeUpServer(speed: Duration.zero)..isGuest = true;

  Future<void> openSettings(WidgetTester tester) => tap(tester, 'Settings and your account');

  testWidgets('starting without an account goes straight to the setup, with no way back to signing in', (tester) async {
    final server = MadeUpServer(speed: Duration.zero);
    await openSetup(tester, server: server);
    await tap(tester, 'Start without an account');
    expect(server.isGuest, isTrue);
    // The invented December has Gmail working already, so its step says so.
    expect(find.textContaining(RegExp(r'^(Connect your email|Gmail is connected)$')), findsOneWidget);
    expect(button('Back'), findsNothing);
  });

  testWidgets('the web app always needs an account', (tester) async {
    await openSetup(tester, device: DeviceKind.iphoneBrowser);
    expect(button('Continue with email'), findsOneWidget);
    expect(button('Start without an account'), findsNothing);
  });

  testWidgets('a guest’s Settings offer an account, and leaving deletes everything', (tester) async {
    final server = guest();
    await openApp(tester, server: server);
    await openSettings(tester);
    expect(button(RegExp('^Add an account to sync, If this phone is lost, so are your entries')), findsOneWidget);
    expect(button('Sign out'), findsNothing);
    await tap(tester, 'Delete everything');
    expect(find.text('Delete everything on this phone?'), findsOneWidget);
    await tester.tap(button('Delete everything').last);
    await tester.pumpAndSettle();
    expect(server.isGuest, isFalse);
    expect(button('Start without an account'), findsOneWidget);
  });

  testWidgets('adding an account keeps everything and asks to sync', (tester) async {
    final server = guest();
    await openApp(tester, server: server);
    await openSettings(tester);
    await tap(tester, RegExp('^Add an account to sync'));
    expect(find.text('Add an account'), findsOneWidget);
    await tester.tap(button('Continue with Google').last);
    await tester.pumpAndSettle();
    expect(server.isGuest, isFalse);
    expect(find.textContaining(RegExp(r'^Sync your [\d,]+ entries\?')), findsOneWidget);
    await tap(tester, 'Not now');
    expect(button(RegExp('^Account,')), findsOneWidget);
  });

  testWidgets('a guest’s sync rows stay in their places and open Add an account', (tester) async {
    await openApp(tester, server: guest());
    openPage(tester.element(find.byType(Navigator).last), const DetailPage(title: 'Test', children: [SyncRow()]));
    await tester.pumpAndSettle();
    expect(button(RegExp('Needs an account')), findsNWidgets(2));
    await tap(tester, RegExp('^Add a device'));
    expect(find.text('Add an account'), findsOneWidget);
  });

  testWidgets('the Inbox reminds a guest once, and Not now ends it', (tester) async {
    await openApp(tester, server: guest());
    await tap(tester, RegExp('^Inbox'));
    final reminder = find.byWidgetPredicate(
      (w) => (w is Text && w.data == 'Add an account to sync') || (w is Words && w.text == 'Add an account to sync'),
    );
    final page = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down);
    await tester.scrollUntilVisible(reminder, 400, scrollable: page.last);
    expect(reminder, findsOneWidget);
    await tap(tester, 'Not now');
    expect(reminder, findsNothing);
    await tap(tester, 'Back');
    await tap(tester, RegExp('^Inbox'));
    expect(reminder, findsNothing);
  });

  testWidgets('a guest who forgot the passcode can only delete everything, and is never signed out', (tester) async {
    final lock = Lock(KeptWhileOpen(), rounds: 1);
    await lock.choose('274910');
    lock.close();
    await openApp(tester, server: guest(), lock: lock);
    expect(button('Forgot it? Delete everything'), findsOneWidget);
    expect(button('Forgot it? Sign out'), findsNothing);
  });

  test('after five wrong passcodes, a guest waits longer for each try instead of losing everything', () async {
    final lock = Lock(KeptWhileOpen(), rounds: 1);
    await lock.choose('274910');
    lock.close();
    for (var i = 0; i < Lock.mostTries; i++) {
      expect(await lock.open('000000', waitsInstead: true), Lock.mostTries - i - 1);
    }
    expect(lock.wait, greaterThan(const Duration(seconds: 50)));
    // While it waits, not even the right passcode is tried.
    expect(await lock.open('274910', waitsInstead: true), 0);
    expect(lock.isLocked, isTrue);
  });
}
