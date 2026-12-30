import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/lock/face_unlock.dart';
import 'package:sumbeam/lock/kept_on_phone.dart';
import 'package:sumbeam/lock/lock.dart';

import 'support.dart';

/// Lets the lock hear the device's name for it. Short waits only, since widget tests keep their own clock.
Future<void> _settle() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.value();
  }
}

Future<Lock> _locked(KeptOnPhone kept, FakeFace face) async {
  final lock = Lock(kept, rounds: 1, face: face);
  await _settle();
  await lock.choose('274910');
  return lock;
}

Future<void> _enter(WidgetTester tester, String passcode) async {
  for (final digit in passcode.split('')) {
    await tester.tap(button(digit).last);
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

Future<void> _openPrivacy(WidgetTester tester, Lock lock) async {
  await openApp(tester, lock: lock);
  await tap(tester, 'Settings and your account');
  await tap(tester, RegExp('^Privacy and security'));
}

void main() {
  setUpAll(loadFonts);

  test('Face ID comes on only next to a passcode, and only after it worked once', () async {
    final kept = KeptWhileOpen();
    final face = FakeFace([FaceAnswer.no, FaceAnswer.yes]);
    final lock = Lock(kept, rounds: 1, face: face);
    await _settle();
    expect(lock.faceName, 'Face ID');
    expect(await lock.turnFaceOn(), isFalse, reason: 'there is no passcode');
    expect(face.asked, 0);
    await lock.choose('274910');
    expect(await lock.turnFaceOn(), isFalse, reason: 'the face didn’t match');
    expect(lock.faceUnlock, isNull);
    expect(await lock.turnFaceOn(), isTrue);
    expect(lock.faceUnlock, 'Face ID');
    await lock.choose('508316');
    expect(lock.faceUnlock, 'Face ID', reason: 'a new passcode keeps it');
    lock.forget();
    expect(lock.faceUnlock, isNull, reason: 'signing out or turning the passcode off forgets it');
  });

  test('a face is as good as the passcode, until the last wrong try', () async {
    final kept = KeptWhileOpen();
    final face = FakeFace([FaceAnswer.yes, FaceAnswer.yes, FaceAnswer.yes]);
    final lock = await _locked(kept, face);
    await lock.turnFaceOn();
    lock.close();
    for (var i = 0; i < Lock.mostTries - 1; i++) {
      await lock.open('111112');
    }
    expect(await lock.openWithFace(), FaceAnswer.yes);
    expect(lock.isLocked, isFalse);
    expect(await lock.openWithFace(), FaceAnswer.no, reason: 'an open lock doesn’t ask');
    lock.close();
    expect(await lock.open('111112'), Lock.mostTries - 1, reason: 'the face cleared the wrong tries');
    for (var i = 0; i < Lock.mostTries - 1; i++) {
      await lock.open('111112');
    }
    expect(await lock.openWithFace(), FaceAnswer.no, reason: 'after the last wrong try only signing in helps');
    expect(face.asked, 2);
    expect(lock.isLocked, isTrue);
  });

  testWidgets('a device without Face ID has no row for it', (tester) async {
    await _openPrivacy(tester, Lock(KeptWhileOpen(), rounds: 1, face: FakeFace(const [], null)));
    expect(button(RegExp('^Unlock with')), findsNothing);
    expect(button(RegExp('^Ask for a passcode')), findsOneWidget);
  });

  testWidgets('Face ID is turned on and off in Settings, and goes with the passcode', (tester) async {
    final face = FakeFace([FaceAnswer.yes]);
    final lock = Lock(KeptWhileOpen(), rounds: 1, face: face);
    await _openPrivacy(tester, lock);
    await tap(tester, RegExp('^Unlock with Face ID'));
    expect(find.text('Turn on the passcode first'), findsOneWidget);
    expect(lock.faceUnlock, isNull);
    await lock.choose('274910');
    await tester.pumpAndSettle();
    await tap(tester, RegExp('^Unlock with Face ID'));
    expect(lock.faceUnlock, 'Face ID');
    expect(find.text('Sumbeam opens with Face ID from now on'), findsOneWidget);
    await tap(tester, RegExp('^Unlock with Face ID'));
    expect(lock.faceUnlock, isNull);
    expect(find.text('Sumbeam asks for the passcode only'), findsOneWidget);
    await tap(tester, RegExp('^Ask for a passcode'));
    expect(lock.hasPasscode, isFalse);
  });

  testWidgets('the lock asks for a face by itself once, and the passcode always works', (tester) async {
    final face = FakeFace([FaceAnswer.yes, FaceAnswer.no, FaceAnswer.yes]);
    final lock = await _locked(KeptWhileOpen(), face);
    await lock.turnFaceOn();
    await openApp(tester, lock: lock);
    lock.close();
    await tester.pumpAndSettle();
    expect(face.asked, 2, reason: 'it asked by itself');
    expect(find.text('Sumbeam is locked'), findsOneWidget, reason: 'a cancel leaves the number pad');
    expect(button('Use Face ID'), findsOneWidget);
    await tap(tester, 'Use Face ID');
    expect(find.text('Sumbeam is locked'), findsNothing);
    expect(face.asked, 3);

    lock.close();
    await tester.pumpAndSettle();
    await _enter(tester, '274910');
    expect(find.text('Sumbeam is locked'), findsNothing, reason: 'the passcode still opens it');
  });

  testWidgets('after too many faces the lock says to type the passcode', (tester) async {
    final lock = await _locked(KeptWhileOpen(), FakeFace([FaceAnswer.yes, FaceAnswer.lockedOut]));
    await lock.turnFaceOn();
    lock.close();
    await openApp(tester, lock: lock);
    expect(find.text('Face ID is off for now. Type your passcode.'), findsOneWidget);
    await _enter(tester, '274910');
    expect(find.text('Sumbeam is locked'), findsNothing);
  });

  testWidgets('without Face ID turned on the lock never asks for a face', (tester) async {
    final face = FakeFace([FaceAnswer.yes]);
    final lock = await _locked(KeptWhileOpen(), face);
    lock.close();
    await openApp(tester, lock: lock);
    expect(find.text('Sumbeam is locked'), findsOneWidget);
    expect(button(RegExp('^Use ')), findsNothing);
    expect(face.asked, 0);
  });

  testWidgets('coming back while locked asks for a face once more, and a cancel doesn’t ask again', (tester) async {
    final lock = await lockedWithFace([FaceAnswer.no, FaceAnswer.no, FaceAnswer.yes]);
    await openApp(tester, lock: lock);
    expect(find.text('Sumbeam is locked'), findsOneWidget, reason: 'the first face was cancelled');
    Future<void> goTo(List<AppLifecycleState> states) async {
      for (final state in states) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
    }

    // What Face ID's own prompt does: Sumbeam is inactive for a moment only.
    await goTo([AppLifecycleState.inactive, AppLifecycleState.resumed]);
    expect(find.text('Sumbeam is locked'), findsOneWidget, reason: 'a cancel is not asked again');
    await goTo([
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]);
    expect(find.text('Sumbeam is locked'), findsOneWidget, reason: 'it asked again, and that was cancelled too');
    await goTo([
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]);
    expect(find.text('Sumbeam is locked'), findsNothing, reason: 'the third face opened it');
  });

  testWidgets('a face added in the phone’s settings turns Face ID off, and the passcode still works', (tester) async {
    final face = FakeFace([FaceAnswer.yes, FaceAnswer.yes]);
    final lock = await _locked(KeptWhileOpen(), face);
    await lock.turnFaceOn();
    expect(face.remembered, isTrue, reason: 'turning it on keeps the secret');
    face.remembered = false;
    lock.close();
    await openApp(tester, lock: lock);
    expect(find.text('Face ID changed, so it is off. Type your passcode.'), findsOneWidget);
    expect(face.asked, 1, reason: 'it never asks the new face');
    expect(lock.faceUnlock, isNull);
    expect(button(RegExp('^Use ')), findsNothing);
    await _enter(tester, '274910');
    expect(find.text('Sumbeam is locked'), findsNothing);
  });

  test('Face ID stays off when the secret can’t be kept', () async {
    final lock = await _locked(KeptWhileOpen(), _NoKeychain([FaceAnswer.yes]));
    expect(await lock.turnFaceOn(), isFalse);
    expect(lock.faceUnlock, isNull);
  });
}

class _NoKeychain extends FakeFace {
  _NoKeychain(super.answers);

  @override
  Future<bool> remember() async => false;
}
