import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/lock/kept_on_phone.dart';
import 'package:sumbeam/lock/lock.dart';
import 'package:sumbeam/lock/passcode_so_far.dart';

import 'package:sumbeam/shared/big_button.dart';

import 'support.dart';

PasscodeSoFar _typed(String digits, [PasscodeSoFar start = const PasscodeSoFar()]) =>
    digits.split('').fold(start, (soFar, digit) => soFar.plus(digit));

Future<void> _enter(WidgetTester tester, String passcode) async {
  for (final digit in passcode.split('')) {
    await tester.tap(button(digit).last);
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

/// The passcode's sum runs outside the test's clock.
Future<void> _letTheSumFinish(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadFonts);

  test('the same six digits twice are a passcode', () {
    final once = _typed('274910').next;
    expect(once.first, '274910');
    expect(_typed('274910', once).isDone, isTrue);
    final wrong = _typed('274911', once).next;
    expect((wrong.first, wrong.typed), (null, ''));
    expect(wrong.problem, contains('didn’t match'));
  });

  test('passcodes that everyone tries first are refused', () {
    for (final easy in ['000000', '777777', '123456', '654321', '890123']) {
      expect(isEasyToGuess(easy), isTrue, reason: easy);
    }
    for (final fine in ['274910', '112233', '135790']) {
      expect(isEasyToGuess(fine), isFalse, reason: fine);
    }
  });

  test('the passcode itself is never kept, and the same one looks different each time', () async {
    final (one, two) = (KeptWhileOpen(), KeptWhileOpen());
    await Lock(one, rounds: 2).choose('274910');
    await Lock(two, rounds: 2).choose('274910');
    expect(one.read('lock-passcode'), isNot(contains('274910')));
    expect(one.read('lock-passcode'), isNot(two.read('lock-passcode')));
  });

  test('it starts locked, opens with the right passcode, and allows five tries in all', () async {
    final kept = KeptWhileOpen();
    await Lock(kept, rounds: 2).choose('274910');
    var lock = Lock(kept, rounds: 2);
    expect(lock.isLocked, isTrue);
    expect(await lock.open('111111'), 4);
    expect(await lock.open('274910'), isNull);
    expect(lock.isLocked, isFalse);

    lock.close();
    for (final left in [4, 3, 2]) {
      expect(await lock.open('111111'), left);
    }
    // Closing and opening the app again doesn't give new tries.
    lock = Lock(kept, rounds: 2);
    expect(await lock.open('111111'), 1);
    expect(await lock.open('111111'), 0);
    expect(await lock.open('274910'), 0);
    expect(lock.isLocked, isTrue);
  });

  test('a passcode from the old setup doesn’t lock any more, and is forgotten', () {
    final kept = KeptWhileOpen();
    for (final name in ['passcode', 'passcode-salt', 'wrong-passcodes']) {
      kept.write(name, '4');
    }
    expect(Lock(kept).isLocked, isFalse);
    expect(kept.read('passcode') ?? kept.read('passcode-salt') ?? kept.read('wrong-passcodes'), isNull);
  });

  testWidgets('while locked, nothing about the money can be read', (tester) async {
    final lock = Lock(KeptWhileOpen(), rounds: 1);
    await lock.choose('274910');
    await openApp(tester, lock: lock);
    lock.close();
    await tester.pumpAndSettle();
    expect(find.text('Sumbeam is locked'), findsOneWidget);
    expect(button(RegExp('৳')), findsNothing);
    expect(words('You have'), findsNothing);
    await _enter(tester, '274910');
    expect(words('You have'), findsOneWidget);
  });

  testWidgets('five wrong tries sign out and take the money off the phone', (tester) async {
    final lock = Lock(KeptWhileOpen(), rounds: 1);
    await lock.choose('274910');
    await openApp(tester, lock: lock);
    await tap(tester, 'Settings and your account');
    lock.close();
    await tester.pumpAndSettle();
    await _enter(tester, '111112');
    expect(find.textContaining('4 tries left'), findsOneWidget);
    for (var i = 0; i < 4; i++) {
      await _enter(tester, '111112');
    }
    expect(find.text('Sign in to open Sumbeam'), findsOneWidget);
    expect(find.text('Settings'), findsNothing);
    expect(lock.hasPasscode, isFalse);
  });

  testWidgets('signing out and deleting the account both go back to the first page', (tester) async {
    await openApp(tester);
    await tap(tester, 'Settings and your account');
    await scrollTo(tester, button(RegExp('^Sign out')));
    await tap(tester, RegExp('^Sign out'));
    await tester.tap(button('Sign out').last);
    await tester.pumpAndSettle();
    expect(button('Continue with email'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());

    await openApp(tester);
    await tap(tester, 'Settings and your account');
    await tap(tester, RegExp('^Account, '));
    await scrollTo(tester, button(RegExp('^Delete my account')));
    await tap(tester, RegExp('^Delete my account'));
    await tap(tester, 'Delete everything');
    expect(find.text('Enter the code'), findsOneWidget);
    await tap(tester, 'Keep my account');
    expect(button('Continue with email'), findsNothing);
    await tap(tester, 'Delete everything');
    // Deleting needs the code from the account's email, so a stolen sign-in alone can't.
    await tester.enterText(find.byType(EditableText), '000000');
    await tap(tester, 'Delete everything');
    expect(find.textContaining('That code isn’t right'), findsOneWidget);
    expect(button('Continue with email'), findsNothing);
    await tester.enterText(find.byType(EditableText), '123456');
    expect(tester.widget<BigButton>(find.widgetWithText(BigButton, 'Delete everything')).isDestructive, isTrue);
    await tap(tester, 'Delete everything');
    expect(button('Continue with email'), findsOneWidget);
  });

  testWidgets('the passcode is turned on, changed and off in Settings', (tester) async {
    final lock = Lock(KeptWhileOpen(), rounds: 1);
    await openApp(tester, lock: lock);
    await tap(tester, 'Settings and your account');
    await tap(tester, RegExp('^Privacy and security'));
    await tap(tester, RegExp('^Ask for a passcode'));
    expect(find.text('Choose a passcode'), findsOneWidget);
    await _enter(tester, '274910');
    // The sixth mark stays in sight for a moment before it asks again.
    await tester.pump(const Duration(milliseconds: 200));
    await _enter(tester, '274910');
    await _letTheSumFinish(tester);
    expect(lock.hasPasscode, isTrue);
    expect(find.text('Sumbeam asks for it from now on'), findsOneWidget);

    await tap(tester, RegExp('^Change passcode'));
    await _enter(tester, '508316');
    // The sixth mark stays in sight for a moment before it asks again.
    await tester.pump(const Duration(milliseconds: 200));
    await _enter(tester, '508316');
    await _letTheSumFinish(tester);
    lock.close();
    await tester.pumpAndSettle();
    await _enter(tester, '508316');
    expect(find.text('Sumbeam is locked'), findsNothing, reason: 'the new one opens it');

    await tap(tester, RegExp('^Ask for a passcode'));
    expect(lock.hasPasscode, isFalse);
    await tester.tap(find.text('Change passcode'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a passcode'), findsNothing, reason: 'it changes nothing while the lock is off');
  });

  testWidgets('a forgotten passcode signs out, after asking', (tester) async {
    final lock = Lock(KeptWhileOpen(), rounds: 1);
    await lock.choose('274910');
    await openApp(tester, lock: lock);
    lock.close();
    await tester.pumpAndSettle();
    await tap(tester, 'Forgot it? Sign out');
    expect(find.text('Sign out of this phone?'), findsOneWidget);
    await tap(tester, 'Keep trying');
    expect(find.text('Sumbeam is locked'), findsOneWidget);
    await tap(tester, 'Forgot it? Sign out');
    await tap(tester, 'Sign out');
    expect(button('Continue with email'), findsOneWidget);
    expect(lock.hasPasscode, isFalse);
  });
}
