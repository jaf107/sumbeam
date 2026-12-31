import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/kept/move_here.dart' show MoveHereRow;
import 'package:sumbeam/kept/move_here_page.dart';
import 'package:sumbeam/kept/move_step.dart';
import 'package:sumbeam/lock/lock.dart';
import 'package:sumbeam/lock/unlock_once_page.dart';
import 'package:sumbeam/money/money_store.dart';
import 'package:sumbeam/money/my_money.dart';
import 'package:sumbeam/settings/privacy_and_security_page.dart';
import 'package:sumbeam/shared/open_page.dart';
import 'package:sumbeam/shared/small_parts.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);

  group('Unlock your iPhone once', () {
    testWidgets('says why it waits, and Try again asks again', (tester) async {
      var tries = 0;
      await openApp(tester);
      await openUnlockOnce(tester, onTryAgain: () => tries++);
      expect(find.text('Unlock your iPhone once'), findsOneWidget);
      expect(
        words('After a restart, iPhones keep Sumbeam’s key closed until you unlock. Your money is safe.'),
        findsOne,
      );
      expect(words('Sumbeam tries again by itself when you unlock.'), findsOneWidget);
      await tap(tester, 'Try again');
      expect(tries, 1);
    });

    testWidgets('shows on its own, before Sumbeam has opened', (tester) async {
      await tester.pumpWidget(UnlockOnceApp(onTryAgain: () {}));
      await tester.pumpAndSettle();
      expect(find.text('Unlock your iPhone once'), findsOneWidget);
      expect(button('Try again'), findsOneWidget);
    });
  });

  group('Moving your money here', () {
    final cases = <MoveStep, (String, List<String>, List<String>)>{
      const UnlockToMove(): ('Unlock to move your money here', [], ['Unlock']),
      const ReadyToMove(): (
        'Keep Sumbeam open and your phone unlocked',
        ['About 2 minutes. Plug in if your battery is low.'],
        ['Start moving'],
      ),
      const Moving(MovePart.downloading, share: 0.4): ('Moving your money here', ['Downloading…'], ['Cancel']),
      const Moving(MovePart.locking, share: 0.8): ('Moving your money here', ['Locking…'], ['Cancel']),
      const Moving(MovePart.checking, share: 0.95): ('Moving your money here', ['Checking…'], ['Cancel']),
      const Moving(MovePart.locking, share: 0.8, isPaused: true): (
        'Moving your money here',
        ['Paused. Nothing is lost. Open Sumbeam to go on.'],
        ['Cancel'],
      ),
      const MoveStopped(0.62): (
        'Moving your money here',
        ['It stopped at 62%. Your money is still safe online.'],
        ['Try again', 'Later'],
      ),
      const Moved(entries: 347, accounts: 9): (
        'Your money is on this phone now',
        ['Locked with your data key. Our server keeps only locked copies.', '347 entries, 9 accounts'],
        ['Open Sumbeam'],
      ),
    };
    for (final MapEntry(key: step, value: (title, lines, buttons)) in cases.entries) {
      testWidgets('$title: ${[...lines, ...buttons].join(', ')}', (tester) async {
        await openApp(tester);
        await openMoveHere(tester, ValueNotifier(step));
        expect(find.text(title), findsOneWidget);
        for (final line in lines) {
          expect(words(line), findsOneWidget);
        }
        for (final name in buttons) {
          expect(button(name), findsOneWidget);
        }
        // Try again keeps its room while moving, but can't be found or tapped.
        if (!buttons.contains('Try again')) expect(button('Try again'), findsNothing);
      });
    }

    testWidgets('each button tells the move code what was tapped, and the page moves nothing itself', (tester) async {
      final tapped = <String>[];
      final step = ValueNotifier<MoveStep>(const UnlockToMove());
      await openApp(tester);
      openFullPage(
        tester.element(find.byType(Navigator).first),
        MoveHerePage(
          step: step,
          onUnlock: () => tapped.add('unlock'),
          onStart: () => tapped.add('start'),
          onTryAgain: () => tapped.add('try again'),
          onStop: () => tapped.add('stop'),
          onOpen: () => tapped.add('open'),
        ),
      );
      await tester.pumpAndSettle();
      for (final (shown, name) in [
        (const UnlockToMove(), 'Unlock'),
        (const ReadyToMove(), 'Start moving'),
        (const Moving(MovePart.downloading, share: 0.1), 'Cancel'),
        (const MoveStopped(0.5), 'Try again'),
        (const MoveStopped(0.5), 'Later'),
        (const Moved(entries: 1, accounts: 1), 'Open Sumbeam'),
      ]) {
        step.value = shown;
        await tester.pumpAndSettle();
        await tap(tester, name);
      }
      expect(tapped, ['unlock', 'start', 'stop', 'try again', 'stop', 'open']);
      expect(step.value, isA<Moved>());
      expect(words('1 entry, 1 account'), findsOneWidget);
    });
  });

  group('Move your money here', () {
    Future<void> openRow(WidgetTester tester) async {
      openFullPage(tester.element(find.byType(Navigator).first), const ListCard(children: [MoveHereRow()]));
      await tester.pumpAndSettle();
    }

    testWidgets('the row starts the move, and is gone once the money is here', (tester) async {
      await openApp(tester);
      await openRow(tester);
      expect(find.text('Once, from our server to this phone'), findsOneWidget);
      await tap(tester, RegExp('^Move your money here'));
      expect(find.text('Keep Sumbeam open and your phone unlocked'), findsOneWidget);
      await tap(tester, 'Start moving');
      expect(find.text('Your money is on this phone now'), findsOneWidget);
      expect(words('347 entries, 9 accounts'), findsOneWidget);
      await tap(tester, 'Open Sumbeam');
      expect(find.text('Move your money here'), findsNothing);
    });

    testWidgets('Open Sumbeam shows the money that just came, without opening Sumbeam again', (tester) async {
      await openApp(tester);
      await openRow(tester);
      final store = MoneyScope.read(tester.element(find.byType(MoveHereRow)));
      // Home as it was before the move: nothing here yet.
      store.show(MyMoney(today: store.now.today, accounts: const [], entries: const []));
      await tap(tester, RegExp('^Move your money here'));
      await tap(tester, 'Start moving');
      expect(store.now.accounts, isEmpty);
      await tap(tester, 'Open Sumbeam');
      expect(store.now.accounts, isNotEmpty);
    });

    testWidgets('with a passcode, Unlock asks for it first', (tester) async {
      await openApp(tester);
      await openRow(tester);
      final lock = LockScope.of(tester.element(find.byType(MoveHereRow)));
      await tester.runAsync(() => lock.choose('123456'));
      await tap(tester, RegExp('^Move your money here'));
      expect(find.text('Unlock to move your money here'), findsOneWidget);
      await tap(tester, 'Unlock');
      expect(lock.isLocked, isTrue);
      await tester.runAsync(() => lock.open('123456'));
      await tester.pumpAndSettle();
      expect(find.text('Keep Sumbeam open and your phone unlocked'), findsOneWidget);
    });

    testWidgets('a build that reads from our server has no row', (tester) async {
      await openApp(tester);
      openFullPage(tester.element(find.byType(Navigator).first), const PrivacyAndSecurityPage());
      await tester.pumpAndSettle();
      expect(find.text('Move your money here'), findsNothing);
    });
  });
}
