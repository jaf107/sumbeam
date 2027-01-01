import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/made_up/made_up_server.dart';
import 'package:sumbeam/money/account.dart';
import 'package:sumbeam/server/email_start.dart';
import 'package:sumbeam/server/server.dart';
import 'package:sumbeam/setup/device_kind.dart';

import 'support.dart';

/// Lets one answer go wrong, as it would without internet.
class _BrokenServer extends MadeUpServer {
  _BrokenServer({this.refusesGmail = false, this.isOffline = false}) : super(speed: Duration.zero);

  bool refusesGmail;
  bool isOffline;

  /// How far back each try asked to read.
  final starts = <StartChoice?>[];

  @override
  Future<void> sendCode(String email, {bool forThisAccount = false}) async {
    if (isOffline) throw ServerProblem.noInternet;
  }

  @override
  Future<GmailAnswer> connectGmail({StartChoice? start}) async {
    if (isOffline) throw ServerProblem.noInternet;
    starts.add(start);
    return refusesGmail ? GmailAnswer.refused : GmailAnswer.allowed;
  }

  @override
  Future<Account?> firstSms() async => null;
}

class _CountsSignOuts extends MadeUpServer {
  _CountsSignOuts() : super(speed: Duration.zero);

  int signOuts = 0;

  @override
  Future<void> signOut({bool evenIfUnsaved = false}) async => signOuts++;
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(EditableText).first, text);
  await tester.pumpAndSettle();
}

Future<void> _signUp(WidgetTester tester, {String email = 'new@example.com'}) async {
  await _useEmail(tester, email);
  await tap(tester, 'Set up Sumbeam');
}

Future<void> _useEmail(WidgetTester tester, String email) async {
  await tap(tester, RegExp('^(Continue|Sign in) with email'));
  await _type(tester, email);
  await tap(tester, 'Send the code');
  await _type(tester, '123456');
  await tap(tester, 'Continue');
}

void main() {
  setUpAll(loadFonts);
  setUp(() {
    // Tests have no clipboard of their own.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (_) async => null,
    );
  });

  testWidgets('with every link on the first page, the promise about their money is still in sight', (tester) async {
    await openSetup(tester);
    final promise = tester.getRect(find.textContaining('It can never move your money'));
    expect(promise.bottom, lessThanOrEqualTo(tester.getTopLeft(button('Continue with Apple')).dy));
    expect(button('Open a backup file').hitTestable(), findsOneWidget);
  });

  testWidgets('the usual way: sign in, Gmail, and the rest is on a list', (tester) async {
    await openSetup(tester);
    await _signUp(tester);
    await tap(tester, 'Connect Gmail');
    expect(words('৳1,18,150'), findsWidgets, reason: 'what the emails say is in BRAC Bank and Trust Bank');

    await tap(tester, 'Finish setting up, 3 left');
    await tap(tester, RegExp('^Check 2 accounts'));
    expect(button('Type an amount to save'), findsOneWidget);
    await tester.enterText(find.byType(EditableText).first, '১৫০০.75');
    await tester.pumpAndSettle();
    expect(find.text('1,500'), findsOneWidget, reason: 'whole taka only');
    await tap(tester, 'Save 1 amount');
    expect(button(RegExp('^Check 1 account,')), findsOneWidget);

    await tap(tester, RegExp('^Check 1 account,'));
    expect(words('What you have'), findsNothing);
    await tap(tester, 'Not mine, EBL card');
    expect(words('All added'), findsOneWidget);
    await tap(tester, 'Undo');
    expect(words('Starting amounts'), findsOneWidget);
    await tap(tester, 'Not mine, EBL card');
    await tap(tester, 'Done');

    await tap(tester, RegExp('^Set up bKash SMS'));
    await tap(tester, 'Set it up');
    await tap(tester, 'Done, wait for one');
    await tap(tester, 'Continue');
    await tap(tester, 'Back');
    await tap(tester, RegExp('^Choose Halal or Regular'));
    await tap(tester, 'Halal. Keeps interest apart');
    await tap(tester, 'Back');
    expect(words('You’re all set'), findsOneWidget);
    expect(button('bKash SMS, Working'), findsOneWidget);
    await tap(tester, 'Home');
    expect(words('৳1,22,800'), findsWidgets, reason: 'and 1,500 in cash and 3,150 in bKash');
    expect(button(RegExp('^Finish setting up')), findsNothing);
  });

  testWidgets('Home works while the emails are still being read', (tester) async {
    await openSetup(tester, server: MadeUpServer(speed: const Duration(seconds: 3)));
    await _signUp(tester);
    await tap(tester, 'Connect Gmail');
    expect(words('You have, still updating'), findsOneWidget);
    await tap(tester, RegExp('^Finish setting up'));
    await tap(tester, RegExp('^Check 1 account,'));
    await tester.enterText(find.byType(EditableText), '500');
    await tester.pumpAndSettle();
    await tap(tester, 'Save 1 amount');
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    await tap(tester, 'Home');
    expect(words('You have'), findsOneWidget);
    expect(words('৳1,18,650'), findsWidgets, reason: 'what was typed meanwhile stays');
  });

  testWidgets('an account that is switched off stays off under another name', (tester) async {
    await openSetup(tester);
    await _signUp(tester);
    await tap(tester, 'Not now');
    await tap(tester, 'Add a bank, card or wallet');
    await _type(tester, 'City Bank');
    await tap(tester, 'Add');
    await tap(tester, 'City Bank is mine');
    await tap(tester, RegExp('^Edit City Bank'));
    await _type(tester, 'Cash');
    expect(find.text('You already have an account with this name.'), findsOneWidget);
    await _type(tester, 'City savings');
    await tap(tester, 'Save');
    await tap(tester, 'Continue');
    await tap(tester, 'Finish setting up, 3 left');
    expect(button(RegExp('^Check 1 account,')), findsOneWidget, reason: 'only cash is left');
  });

  testWidgets('the Android app sets up without Gmail, since it can\'t connect it yet', (tester) async {
    androidApp();
    await openSetup(tester, device: DeviceKind.android);
    await _useEmail(tester, 'new@example.com');
    expect(find.text('Connect your Gmail'), findsNothing);
    expect(find.text('Add your accounts'), findsOneWidget);
    await tap(tester, 'Set up Sumbeam');
    expect(find.text('Add your accounts'), findsOneWidget);
    expect(button(RegExp('Gmail')), findsNothing);
    await tap(tester, 'Back');
    expect(find.text('You’re new here'), findsOneWidget);
  });

  testWidgets('without email, the person adds accounts by hand and Home still works', (tester) async {
    await openSetup(tester);
    await _signUp(tester);
    await tap(tester, 'Not now');
    expect(find.text('Add your accounts'), findsOneWidget);
    await tap(tester, 'Add a bank, card or wallet');
    await _type(tester, 'City Bank');
    await tap(tester, 'Add');
    await tap(tester, 'Continue');
    expect(find.textContaining('reading your bank emails'), findsNothing);
    await tap(tester, 'Finish setting up, 3 left');
    expect(button(RegExp('^Check 2 accounts')), findsOneWidget);
    await tap(tester, RegExp('^Set up bKash SMS'));
    await tap(tester, RegExp('^I don’t need this'));
    await tap(tester, 'Back');
    expect(button('bKash SMS, Not used'), findsOneWidget);
  });

  testWidgets('an account that exists opens Home straight after signing in', (tester) async {
    await openSetup(tester);
    await _useEmail(tester, 'back@example.com');
    expect(words('You have'), findsOneWidget);
  });

  testWidgets('a new account is offered the setup, or a look around first', (tester) async {
    await openSetup(tester);
    await _useEmail(tester, 'other@example.com');
    expect(find.text('You’re new here'), findsOneWidget);
    expect(
      words('There’s no Sumbeam account for other@example.com yet. Setting one up takes about a minute.'),
      findsOneWidget,
    );
    await tap(tester, 'Look around first');
    expect(button(RegExp('^Finish setting up')), findsOneWidget);
  });

  testWidgets('a wrong or short code, and half an email address, are explained', (tester) async {
    await openSetup(tester);
    await tap(tester, 'Continue with email');
    await _type(tester, 'new@');
    await tap(tester, 'Send the code');
    expect(find.text('Type your whole email address.'), findsOneWidget);
    await _type(tester, 'new@example.com');
    await tap(tester, 'Send the code');
    await _type(tester, '12');
    await tap(tester, 'Continue');
    expect(find.text('Type all 6 digits.'), findsOneWidget);
    await _type(tester, '111 111');
    await tap(tester, 'Continue');
    expect(find.text('That code isn’t right. Use the one in the newest email.'), findsOneWidget);
  });

  testWidgets('no internet while sending the code', (tester) async {
    final server = _BrokenServer(isOffline: true);
    await openSetup(tester, server: server);
    await tap(tester, 'Continue with email');
    await _type(tester, 'new@example.com');
    await tap(tester, 'Send the code');
    expect(find.text(ServerProblem.noInternet.message), findsOneWidget);
    server.isOffline = false;
    await tap(tester, 'Send the code');
    expect(find.text('Enter the code'), findsOneWidget);
  });

  testWidgets('the start date can be changed before connecting Gmail, and is still there after a no', (tester) async {
    final server = _BrokenServer(refusesGmail: true);
    await openSetup(tester, server: server);
    await _signUp(tester);
    expect(find.textContaining(', 90 days back.'), findsOneWidget);
    await tap(tester, 'Change the start date');
    await tap(tester, RegExp('^The last year'));
    await tap(tester, 'Use this');
    expect(find.textContaining(', a year back.'), findsOneWidget);
    await tap(tester, 'Connect Gmail');
    server.refusesGmail = false;
    await tap(tester, 'Try again');
    expect(server.starts, [StartChoice.year, StartChoice.year]);
  });

  testWidgets('Gmail refused, then it works', (tester) async {
    final server = _BrokenServer(refusesGmail: true);
    await openSetup(tester, server: server);
    await _signUp(tester);
    await tap(tester, 'Connect Gmail');
    expect(find.text('Gmail isn’t connected'), findsOneWidget);
    server.refusesGmail = false;
    await tap(tester, 'Try again');
    expect(button(RegExp('^Finish setting up')), findsOneWidget);
  });

  testWidgets('no internet while connecting Gmail is explained, and trying again works', (tester) async {
    final server = _BrokenServer();
    await openSetup(tester, server: server);
    await _signUp(tester);
    server.isOffline = true;
    await tap(tester, 'Connect Gmail');
    expect(find.text(ServerProblem.noInternet.message), findsOneWidget);
    server.isOffline = false;
    await tap(tester, 'Connect Gmail');
    expect(button(RegExp('^Finish setting up')), findsOneWidget);
  });

  testWidgets('no SMS arrives, so one is pasted', (tester) async {
    await openSetup(tester, server: _BrokenServer());
    await _signUp(tester);
    await tap(tester, 'Not now');
    await tap(tester, 'Continue');
    await tap(tester, RegExp('^Finish setting up'));
    await tap(tester, RegExp('^Set up bKash SMS'));
    await tap(tester, 'Set it up');
    expect(find.text('Connect Gmail first'), findsOneWidget, reason: 'Gmail was left for later');
    await tap(tester, 'Paste SMS instead');
    await _type(tester, 'Hello');
    await tap(tester, 'Read it');
    expect(find.textContaining('found no payment'), findsOneWidget);
    await _type(tester, 'Balance Tk 3,150.00');
    await tap(tester, 'Read it');
    expect(words('SMS is working'), findsOneWidget);
  });

  testWidgets('an iPhone’s browser first asks for the icon', (tester) async {
    await openSetup(tester, device: DeviceKind.iphoneBrowser);
    await tap(tester, 'Add it to your Home Screen first');
    expect(find.text('Add Sumbeam to your Home Screen'), findsOneWidget);
    expect(find.textContaining('Safari'), findsNothing, reason: 'it may be Chrome');
    await tap(tester, 'Carry on in this browser');
    expect(button('Continue with email'), findsOneWidget, reason: 'back on the first page');
  });

  group('Back', () {
    testWidgets('is on every step, and what was answered stays', (tester) async {
      await openSetup(tester, device: DeviceKind.iphoneBrowser);
      expect(button('Back'), findsNothing, reason: 'the first page has nothing before it');
      await tap(tester, 'Add it to your Home Screen first');
      await tap(tester, 'Carry on in this browser');
      await _signUp(tester);
      await tap(tester, 'Not now');
      await tap(tester, 'Back');
      expect(find.text('Connect your email'), findsOneWidget);
      await tap(tester, 'Back');
      expect(find.text('You’re new here'), findsOneWidget);
      await tap(tester, 'Back');
      expect(find.text('You’re signed in'), findsOneWidget, reason: 'nobody signs in twice');
      expect(words('As new@example.com. Carry on where you were.'), findsOneWidget);
      expect(button('Back'), findsNothing, reason: 'another sign-in goes through Use another account');

      await tap(tester, 'Continue');
      await tap(tester, 'Set up Sumbeam');
      await tap(tester, 'Connect Gmail');
      expect(button(RegExp('^Finish setting up')), findsOneWidget, reason: 'nothing else is asked');
    });

    testWidgets('and another account signs the first one out', (tester) async {
      final server = _CountsSignOuts();
      await openSetup(tester, server: server);
      await _signUp(tester);
      await tap(tester, 'Back');
      await tap(tester, 'Use another account');
      expect(server.signOuts, 1);
      expect(button('Continue with email'), findsOneWidget, reason: 'back on the first page');
      expect(button('Back'), findsNothing);
      await _useEmail(tester, 'other@example.com');
      expect(find.text('You’re new here'), findsOneWidget);
    });

    testWidgets('works for accounts added by hand, and for someone who is back', (tester) async {
      await openSetup(tester);
      await _signUp(tester);
      await tap(tester, 'My bank emails go somewhere else');
      await tap(tester, 'Back');
      expect(find.text('Connect your email'), findsOneWidget);
      await tap(tester, 'Back');
      await tap(tester, 'Use another account');
      await _useEmail(tester, 'back@example.com');
      expect(words('You have'), findsOneWidget, reason: 'an account that exists opens Home');
    });
  });

  testWidgets('typed text is large enough, so an iPhone doesn’t zoom in', (tester) async {
    await openSetup(tester);
    await tap(tester, 'Continue with email');
    final box = tester.widget<EditableText>(find.byType(EditableText));
    expect(box.style.fontSize, greaterThanOrEqualTo(16));
  });

  testWidgets('every page fits every window', (tester) async {
    for (final (size, textScale) in [...windows, (const Size(1024, 768), 1.0)]) {
      await openSetup(tester, size: size, textScale: textScale, device: DeviceKind.iphoneBrowser);
      await tap(tester, 'Add it to your Home Screen first');
      await tap(tester, 'Carry on in this browser');
      await _signUp(tester);
      await tap(tester, 'My bank emails go somewhere else');
      await tap(tester, 'Connect a Gmail');
      await tap(tester, RegExp('^Finish setting up'));
      await scrollTo(tester, button(RegExp('^Check')));
      await tap(tester, RegExp('^Check'));
      // The boxes scroll too, so the page has to be named.
      final page = find.descendant(of: find.byType(ListView).last, matching: find.byType(Scrollable)).first;
      await tester.scrollUntilVisible(find.byType(EditableText).first, 150, scrollable: page);
      await tester.enterText(find.byType(EditableText).first, '999999999');
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(button('Save 1 amount'), 150, scrollable: page);
      await tap(tester, 'Save 1 amount');
      await tester.pumpWidget(const SizedBox());
    }
  });
}
