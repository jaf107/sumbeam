import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/made_up/made_up_server.dart';
import 'package:sumbeam/money/account.dart';
import 'package:sumbeam/server/server.dart';
import 'package:sumbeam/setup/device_kind.dart';

import 'support.dart';

/// Lets one answer go wrong, as it would without internet.
class _BrokenServer extends MadeUpServer {
  _BrokenServer({this.refusesGmail = false, this.dropsReading = false, this.isOffline = false})
    : super(speed: Duration.zero);

  bool refusesGmail;
  bool dropsReading;
  bool isOffline;

  @override
  Future<void> sendCode(String email, {bool forThisAccount = false}) async {
    if (isOffline) throw ServerProblem.noInternet;
  }

  @override
  Future<GmailAnswer> connectGmail() async => isOffline
      ? throw ServerProblem.noInternet
      : refusesGmail
      ? GmailAnswer.refused
      : GmailAnswer.allowed;

  @override
  Stream<EmailProgress> readEmails() => dropsReading ? Stream.error(ServerProblem.noInternet) : super.readEmails();

  @override
  Future<Account?> firstSms() async => null;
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
  await tap(tester, 'Use my email');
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

  testWidgets('the usual way, from the first page to Home', (tester) async {
    await openSetup(tester);
    await _signUp(tester);
    await tap(tester, 'Connect Gmail');

    expect(find.text('Which of these are yours?'), findsOneWidget);
    await tap(tester, 'Trust Bank is mine');
    await tap(tester, 'Continue');

    expect(find.text('Check your starting amounts'), findsOneWidget);
    expect(button(RegExp('^Trust Bank')), findsNothing, reason: 'It was turned off a page earlier');
    await tap(tester, RegExp('^Cash, '));
    await tap(tester, '5');
    await tap(tester, '00');
    await tap(tester, 'Save');
    expect(button(RegExp('^Cash, .*৳500')), findsOneWidget);
    await tap(tester, 'Continue');

    await tap(tester, 'Yes, set it up');
    await tap(tester, 'Copy my key and get the shortcut');
    expect(find.text('bKash is connected'), findsOneWidget);
    await tap(tester, 'Continue');

    await tap(tester, 'Halal. Keeps interest apart');
    await tap(tester, 'Agree and continue');
    await _toHome(tester);

    expect(words('৳90,050'), findsOneWidget, reason: '86,400 in BRAC Bank, 500 in cash and 3,150 in bKash');
    expect(find.text('EBL card has no amount yet'), findsOneWidget);
    await tap(tester, 'Go to Home');
    expect(words('You have'), findsOneWidget);
    expect(words('৳90,050'), findsWidgets);
  });

  testWidgets('an account that is there twice is merged, and a wrong name or kind is put right', (tester) async {
    await openSetup(tester);
    await _signUp(tester);
    await tap(tester, 'Connect Gmail');
    await tap(tester, RegExp('^Edit Trust Bank'));
    await tap(tester, RegExp('^Merge into another account'));
    await tester.tap(button(RegExp('^BRAC Bank')).last);
    await tester.pumpAndSettle();
    expect(button(RegExp('^Edit Trust Bank')), findsNothing);
    await tap(tester, 'Undo');
    expect(button(RegExp('^Edit Trust Bank')), findsOneWidget);

    // Switched off under its old name, it stays off under the new one.
    await tap(tester, 'EBL card is mine');
    await tap(tester, RegExp('^Edit EBL card'));
    await _type(tester, 'BRAC Bank');
    expect(find.text('You already have an account with this name.'), findsOneWidget);
    await _type(tester, 'EBL debit');
    await tap(tester, 'Bank');
    await tap(tester, 'Save');
    await tap(tester, 'Continue');
    expect(button(RegExp('EBL')), findsNothing);
    expect(button(RegExp('^Trust Bank')), findsOneWidget);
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
    await tap(tester, 'Continue');
    await tap(tester, 'No');
    await tap(tester, 'Decide later');
    await _toHome(tester);
    expect(find.text('Entries start today'), findsOneWidget);
    expect(find.text('2 accounts have no amount yet'), findsOneWidget);
    await tap(tester, 'Go to Home');
    expect(button('Finish setting up bKash'), findsNothing, reason: 'The person said no');
  });

  testWidgets('leaving bKash for later keeps a line on Home', (tester) async {
    await openSetup(tester);
    await _signUp(tester);
    await tap(tester, 'Not now');
    await tap(tester, 'Continue');
    await tap(tester, 'Continue');
    await tap(tester, 'Yes, set it up');
    await tap(tester, 'Do this later');
    await tap(tester, 'Decide later');
    await _toHome(tester);
    await tap(tester, 'Go to Home');
    await tap(tester, RegExp('^Finish setting up bKash'));
    await tap(tester, 'Set it up');
    await tap(tester, 'Paste SMS myself instead');
    await _type(tester, 'You have received Tk 500.00 from a friend. Balance Tk 3,150.00');
    await tap(tester, 'Read it');
    expect(find.text('SMS is working'), findsOneWidget);
  });

  testWidgets('someone who comes back gets everything, and only sets up this phone', (tester) async {
    await openSetup(tester);
    await tap(tester, 'I’ve used Sumbeam before');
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
    await tap(tester, 'I’ve used Sumbeam before');
    await _useEmail(tester, 'other@example.com');
    expect(find.text('We can’t find your account'), findsOneWidget);
  });

  testWidgets('a wrong or short code, and half an email address, are explained', (tester) async {
    await openSetup(tester);
    await tap(tester, 'Get started');
    await tap(tester, 'Use my email');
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
    await tap(tester, 'Use my email');
    await _type(tester, 'new@example.com');
    await tap(tester, 'Send the code');
    expect(find.text(ServerProblem.noInternet.message), findsOneWidget);
    server.isOffline = false;
    await tap(tester, 'Send the code');
    expect(find.text('Enter the code'), findsOneWidget);
  });

  testWidgets('Gmail refused, then the connection drops, then it works', (tester) async {
    final server = _BrokenServer(refusesGmail: true, dropsReading: true);
    await openSetup(tester, server: server);
    await _signUp(tester);
    await tap(tester, 'Connect Gmail');
    expect(find.text('Gmail isn’t connected'), findsOneWidget);
    server.refusesGmail = false;
    await tap(tester, 'Try again');
    expect(find.text('Reading stopped halfway'), findsOneWidget);
    expect(find.text(ServerProblem.noInternet.message), findsOneWidget);
    server.dropsReading = false;
    await tap(tester, 'Try again');
    expect(find.text('Which of these are yours?'), findsOneWidget);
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
    expect(find.text('Which of these are yours?'), findsOneWidget);
  });

  testWidgets('coming back on a computer leaves SMS as they are', (tester) async {
    await openSetup(tester, device: DeviceKind.computer);
    await tap(tester, 'I’ve used Sumbeam before');
    await _useEmail(tester, 'back@example.com');
    expect(find.text('SMS needs setting up on this phone'), findsNothing);
    await tap(tester, 'Continue');
    await _toHome(tester);
    expect(find.text('Finish setting up bKash'), findsNothing);
  });

  testWidgets('no SMS arrives, so one is pasted', (tester) async {
    await openSetup(tester, server: _BrokenServer());
    await _signUp(tester);
    await tap(tester, 'Not now');
    await tap(tester, 'Continue');
    await tap(tester, 'Continue');
    await tap(tester, 'Yes, set it up');
    await tap(tester, 'Copy my key and get the shortcut');
    await tap(tester, 'Nothing arrived');
    await tap(tester, 'Paste a bKash SMS instead');
    await _type(tester, 'Hello');
    await tap(tester, 'Read it');
    expect(find.textContaining('found no payment'), findsOneWidget);
    await _type(tester, 'Balance Tk 3,150.00');
    await tap(tester, 'Read it');
    expect(find.text('bKash is connected'), findsOneWidget);
  });

  testWidgets('each device gets its own steps', (tester) async {
    await openSetup(tester, device: DeviceKind.iphoneBrowser);
    await tap(tester, 'Get started');
    expect(find.text('Add Sumbeam to your Home Screen'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());

    for (final (device, answer) in [
      (DeviceKind.computer, 'Yes, I’ll finish it on my phone'),
      (DeviceKind.android, 'Yes, set it up'),
    ]) {
      await openSetup(tester, device: device);
      await _signUp(tester);
      await tap(tester, 'Not now');
      await tap(tester, 'Continue');
      await tap(tester, 'Continue');
      await tap(tester, answer);
      expect(
        find.text(device == DeviceKind.computer ? 'Halal or Regular?' : 'Paste your latest bKash SMS'),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('every page fits every window', (tester) async {
    for (final (size, textScale) in [...windows, (const Size(1024, 768), 1.0)]) {
      await openSetup(tester, size: size, textScale: textScale, device: DeviceKind.iphoneBrowser);
      await tap(tester, 'Get started');
      await tap(tester, 'Carry on in Safari');
      await _useEmail(tester, 'new@example.com');
      await tap(tester, 'My bank emails go somewhere else');
      await tap(tester, 'Connect a Gmail');
      await tap(tester, 'Continue');
      await tap(tester, 'Continue');
      await tap(tester, 'Yes, set it up');
      await tap(tester, 'Copy my key and get the shortcut');
      await tap(tester, 'Continue');
      await tap(tester, RegExp('^Regular'));
      await tap(tester, 'Agree and continue');
      await _toHome(tester);
      await tap(tester, 'Go to Home');
      await tester.pumpWidget(const SizedBox());
    }
  });
}
