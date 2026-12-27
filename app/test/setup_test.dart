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
  await tester.enterText(find.byType(EditableText), text);
  await tester.pumpAndSettle();
}

Future<void> _signUp(WidgetTester tester, {String email = 'new@example.com'}) async {
  await tap(tester, 'Get started');
  await _useEmail(tester, email);
}

Future<void> _useEmail(WidgetTester tester, String email) async {
  await tap(tester, RegExp('^Sign (up|in) with email'));
  await _type(tester, email);
  await tap(tester, 'Send the code');
  await _type(tester, '123456');
  await tap(tester, 'Continue');
}

Future<void> _passcode(WidgetTester tester, String passcode) async {
  for (final digit in passcode.split('')) {
    await tester.tap(button(digit));
    await tester.pump();
  }
  await tester.pumpAndSettle(const Duration(milliseconds: 200));
}

Future<void> _toHome(WidgetTester tester) async {
  await tap(tester, 'Choose a passcode');
  await _passcode(tester, '274910');
  await _passcode(tester, '274910');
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

  testWidgets('the usual way: sign in, Gmail, a passcode, and the rest is on a list', (tester) async {
    await openSetup(tester);
    await _signUp(tester);
    await tap(tester, 'Connect Gmail');
    await _toHome(tester);
    expect(words('৳118,150'), findsWidgets, reason: 'what the emails say is in BRAC Bank and Trust Bank');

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
    await tap(tester, 'Copy my key and get the shortcut');
    await tap(tester, 'Back');
    await tap(tester, RegExp('^Choose Halal or Regular'));
    await tap(tester, 'Halal. Keeps interest apart');
    await tap(tester, 'Back');
    expect(words('You’re all set'), findsOneWidget);
    expect(button('bKash SMS, Working'), findsOneWidget);
    await tap(tester, 'Home');
    expect(words('৳122,800'), findsWidgets, reason: 'and 1,500 in cash and 3,150 in bKash');
    expect(button(RegExp('^Finish setting up')), findsNothing);
  });

  testWidgets('Home works while the emails are still being read', (tester) async {
    await openSetup(tester, server: MadeUpServer(speed: const Duration(seconds: 3)));
    await _signUp(tester);
    await tap(tester, 'Connect Gmail');
    expect(
      words(
        'Sumbeam is reading your bank emails meanwhile. Six digits open it each time. Face ID comes with the iPhone app.',
      ),
      findsOneWidget,
    );
    await _toHome(tester);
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
    expect(words('৳118,650'), findsWidgets, reason: 'what was typed meanwhile stays');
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
    await _toHome(tester);
    await tap(tester, 'Finish setting up, 3 left');
    expect(button(RegExp('^Check 1 account,')), findsOneWidget, reason: 'only cash is left');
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
    await _toHome(tester);
    await tap(tester, 'Finish setting up, 3 left');
    expect(button(RegExp('^Check 2 accounts')), findsOneWidget);
    await tap(tester, RegExp('^Set up bKash SMS'));
    await tap(tester, RegExp('^I don’t need this'));
    await tap(tester, 'Back');
    expect(button('bKash SMS, Not used'), findsOneWidget);
  });

  testWidgets('someone who comes back gets everything, and only sets up this phone', (tester) async {
    await openSetup(tester);
    await tap(tester, 'Sign in');
    await _useEmail(tester, 'back@example.com');
    expect(find.text('Everything is back'), findsOneWidget);
    expect(find.text('Gmail is still connected'), findsOneWidget);
    await tap(tester, 'Continue');
    await tap(tester, 'Do this later');
    await _toHome(tester);
    expect(words('You have'), findsOneWidget);
  });

  testWidgets('the wrong email at sign-in finds no account', (tester) async {
    await openSetup(tester);
    await tap(tester, 'Sign in');
    await _useEmail(tester, 'other@example.com');
    expect(find.text('We can’t find your account'), findsOneWidget);
  });

  testWidgets('a wrong or short code, and half an email address, are explained', (tester) async {
    await openSetup(tester);
    await tap(tester, 'Get started');
    await tap(tester, 'Sign up with email');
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
    await tap(tester, 'Get started');
    await tap(tester, 'Sign up with email');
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
    expect(find.text('Lock Sumbeam'), findsOneWidget);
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
    expect(find.text('Lock Sumbeam'), findsOneWidget);
  });

  testWidgets('coming back on a computer leaves SMS as they are', (tester) async {
    await openSetup(tester, device: DeviceKind.computer);
    await tap(tester, 'Sign in');
    await _useEmail(tester, 'back@example.com');
    expect(find.text('SMS needs setting up on this phone'), findsNothing);
    await tap(tester, 'Continue');
    await _toHome(tester);
    expect(find.text('SMS needs setting up on this phone'), findsNothing);
  });

  testWidgets('no SMS arrives, so one is pasted', (tester) async {
    await openSetup(tester, server: _BrokenServer());
    await _signUp(tester);
    await tap(tester, 'Not now');
    await tap(tester, 'Continue');
    await _toHome(tester);
    await tap(tester, RegExp('^Finish setting up'));
    await tap(tester, RegExp('^Set up bKash SMS'));
    await tap(tester, 'Set it up');
    await tap(tester, 'Copy my key and get the shortcut');
    await tap(tester, 'Nothing arrived');
    await tap(tester, 'Paste a bKash SMS instead');
    await _type(tester, 'Hello');
    await tap(tester, 'Read it');
    expect(find.textContaining('found no payment'), findsOneWidget);
    await _type(tester, 'Balance Tk 3,150.00');
    await tap(tester, 'Read it');
    expect(words('SMS is working'), findsOneWidget);
  });

  testWidgets('an iPhone’s browser first asks for the icon', (tester) async {
    await openSetup(tester, device: DeviceKind.iphoneBrowser);
    await tap(tester, 'Get started');
    expect(find.text('Add Sumbeam to your Home Screen'), findsOneWidget);
    expect(find.textContaining('Safari'), findsNothing, reason: 'it may be Chrome');
    await tap(tester, 'Carry on in this browser');
    expect(find.text('Add Sumbeam to your Home Screen'), findsNothing);
  });

  group('Back', () {
    String typed(WidgetTester tester) => tester.widget<EditableText>(find.byType(EditableText)).controller.text;

    testWidgets('is on every step, and what was answered stays', (tester) async {
      await openSetup(tester, device: DeviceKind.iphoneBrowser);
      expect(button('Back'), findsNothing, reason: 'the first page has nothing before it');
      await tap(tester, 'Get started');
      await tap(tester, 'Carry on in this browser');
      await _useEmail(tester, 'new@example.com');
      await tap(tester, 'Connect Gmail');
      await tap(tester, 'Choose a passcode');

      await tap(tester, 'Back');
      expect(find.text('Lock Sumbeam'), findsOneWidget);
      await tap(tester, 'Back');
      expect(find.text('Gmail is connected'), findsOneWidget);
      await tap(tester, 'Back');
      expect(typed(tester), 'new@example.com', reason: 'a code works once, so that page is skipped');
      await tap(tester, 'Back');
      await tap(tester, 'Back');
      await tap(tester, 'Back');
      expect(button('Back'), findsNothing);

      await tap(tester, 'Get started');
      await tap(tester, 'Carry on in this browser');
      await tap(tester, 'Sign up with email');
      await tap(tester, 'Send the code');
      expect(find.text('Gmail is connected'), findsOneWidget, reason: 'the same address needs no new code');
      await tap(tester, 'Continue');
      await _toHome(tester);
      expect(button(RegExp('^Finish setting up')), findsOneWidget);
    });

    testWidgets('and another address signs the first one out', (tester) async {
      final server = _CountsSignOuts();
      await openSetup(tester, server: server);
      await _signUp(tester);
      await tap(tester, 'Connect Gmail');
      await tap(tester, 'Back');
      await tap(tester, 'Back');
      await _type(tester, 'other@example.com');
      await tap(tester, 'Send the code');
      expect(server.signOuts, 1);
      await _type(tester, '123456');
      await tap(tester, 'Continue');
      expect(find.text('Connect your email'), findsOneWidget, reason: 'this one has no Gmail yet');
    });

    testWidgets('works for accounts added by hand, and for someone who is back', (tester) async {
      await openSetup(tester);
      await _signUp(tester);
      await tap(tester, 'My bank emails go somewhere else');
      await tap(tester, 'Back');
      expect(find.text('Connect your email'), findsOneWidget);
      await tap(tester, 'Back');
      await tap(tester, 'Back');
      await tap(tester, 'Back');
      await tap(tester, 'Sign in');
      await _useEmail(tester, 'back@example.com');
      expect(find.text('Everything is back'), findsOneWidget);
      await tap(tester, 'Back');
      expect(typed(tester), 'back@example.com');
      await tap(tester, 'Send the code');
      expect(find.text('Everything is back'), findsOneWidget);
    });
  });

  testWidgets('typed text is large enough, so an iPhone doesn’t zoom in', (tester) async {
    await openSetup(tester);
    await tap(tester, 'Get started');
    await tap(tester, 'Sign up with email');
    final box = tester.widget<EditableText>(find.byType(EditableText));
    expect(box.style.fontSize, greaterThanOrEqualTo(16));
  });

  testWidgets('every page fits every window', (tester) async {
    for (final (size, textScale) in [...windows, (const Size(1024, 768), 1.0)]) {
      await openSetup(tester, size: size, textScale: textScale, device: DeviceKind.iphoneBrowser);
      await tap(tester, 'Get started');
      await tap(tester, 'Carry on in this browser');
      await _useEmail(tester, 'new@example.com');
      await tap(tester, 'My bank emails go somewhere else');
      await tap(tester, 'Connect a Gmail');
      await _toHome(tester);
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
