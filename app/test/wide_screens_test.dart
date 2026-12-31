import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/accounts/account_page.dart';
import 'package:sumbeam/entries/add_entry.dart';
import 'package:sumbeam/entries/entry_page.dart';
import 'package:sumbeam/inbox/inbox_screen.dart';
import 'package:sumbeam/inbox/question_page.dart';
import 'package:sumbeam/lock/kept_on_phone.dart';
import 'package:sumbeam/lock/lock.dart';
import 'package:sumbeam/look/looks.dart';
import 'package:sumbeam/made_up/december.dart';
import 'package:sumbeam/money/account.dart';
import 'package:sumbeam/money/my_money.dart';
import 'package:sumbeam/activity/activity_screen.dart';
import 'package:sumbeam/settings/settings_screen.dart';
import 'package:sumbeam/settings/account_page.dart';
import 'package:sumbeam/settings/appearance_page.dart';
import 'package:sumbeam/setup/device_kind.dart';
import 'package:sumbeam/setup/finish_setup_page.dart';
import 'package:sumbeam/setup/starting_amounts_page.dart';
import 'package:sumbeam/shared/bottom_bar.dart';
import 'package:sumbeam/shared/entry_row.dart';
import 'package:sumbeam/shared/search_field.dart';
import 'package:sumbeam/shared/side_menu.dart';
import 'package:sumbeam/shared/tap_area.dart';

import 'support.dart';

const _computer = Size(1440, 900);

/// Tablets both ways, laptops, and a very large screen.
const _wide = [
  (Size(744, 1133), 1.0),
  (Size(820, 1180), 1.35),
  (Size(1024, 768), 1.0),
  (Size(1180, 820), 2.0),
  (Size(1200, 640), 1.0),
  (Size(1470, 800), 1.0),
  (Size(2560, 1440), 1.0),
];

Future<void> _openOnComputer(WidgetTester tester, {Size size = _computer, MyMoney? data}) =>
    openApp(tester, data: data ?? december, size: size, device: DeviceKind.computer);

Future<void> _menu(WidgetTester tester, String name) async {
  final place = find.byWidgetPredicate((widget) => widget is TapArea && widget.label.startsWith(name));
  await tester.tap(find.descendant(of: find.byType(SideMenu), matching: place));
  await tester.pumpAndSettle();
}

/// The entry open on the right.
String _open(WidgetTester tester) => tester.widget<EntryPage>(find.byType(EntryPage)).id;

Future<void> _type(WidgetTester tester, List<LogicalKeyboardKey> keys) async {
  for (final key in keys) {
    await tester.sendKeyEvent(key);
  }
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadFonts);
  WidgetController.hitTestWarningShouldBeFatal = true;

  testWidgets('the menu takes the place of the bottom bar, and reaches everything', (tester) async {
    await _openOnComputer(tester);
    expect(find.byType(BottomBar), findsNothing);
    expect(words('Sumbeam'), findsOneWidget);
    expect(button(RegExp('^Inbox, .* waiting')), findsOneWidget, reason: 'a screen reader must find the menu');
    for (final name in ['Activity', 'Months', 'Inbox', 'Settings', 'Accounts', 'Home']) {
      await _menu(tester, name);
      expect(button('Back'), findsNothing, reason: '$name has nothing to go back to');
    }
  });

  testWidgets('adding stands at the top of the menu, above Home', (tester) async {
    for (final size in const [_computer, Size(820, 1180)]) {
      await _openOnComputer(tester, size: size);
      Finder inMenu(String name) => find.descendant(of: find.byType(SideMenu), matching: button(name));
      expect(tester.getBottomLeft(inMenu('Add an entry')).dy, lessThan(tester.getTopLeft(inMenu('Home')).dy));
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('Settings stands at the bottom of the menu, with the email of the account', (tester) async {
    for (final size in const [_computer, Size(820, 1180)]) {
      await _openOnComputer(tester, size: size);
      Finder inMenu(Pattern name) => find.descendant(of: find.byType(SideMenu), matching: button(name));
      final settings = inMenu('Settings, you@example.com');
      expect(tester.getTopLeft(settings).dy, greaterThan(tester.getBottomLeft(inMenu(RegExp('^Inbox'))).dy));
      expect(words('you@example.com'), size == _computer ? findsOneWidget : findsNothing);
      await _menu(tester, 'Settings');
      expect(button(RegExp('^Sign out')), findsOneWidget, reason: 'Sign out is on Settings itself');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a computer can make the menu narrow, and remembers it; a tablet has no such button', (tester) async {
    final kept = KeptWhileOpen();
    await openApp(tester, data: december, size: _computer, device: DeviceKind.computer, lock: Lock(kept));
    await tap(tester, 'Collapse the menu');
    expect(words('Sumbeam'), findsNothing);
    expect(tester.getSize(find.byType(SideMenu)).width, 92);
    await _menu(tester, 'Months');
    expect(button('Back'), findsNothing);
    await tester.pumpWidget(const SizedBox());

    await openApp(tester, data: december, size: _computer, device: DeviceKind.computer, lock: Lock(kept));
    expect(tester.getSize(find.byType(SideMenu)).width, 92, reason: 'the choice is kept on this computer');
    await tap(tester, 'Expand the menu');
    expect(words('Sumbeam'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());

    await _openOnComputer(tester, size: const Size(820, 1180));
    expect(button(RegExp('the menu')), findsNothing);
  });

  testWidgets('a phone keeps its bottom bar, also when it lies on its side', (tester) async {
    for (final size in const [Size(390, 844), Size(932, 430)]) {
      await openApp(tester, size: size);
      expect(find.byType(BottomBar), findsOneWidget);
      expect(find.byType(SideMenu), findsNothing);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('Home shows where the money is and which days without a tap', (tester) async {
    await _openOnComputer(tester);
    expect(words('৳1,18,150'), findsOneWidget);
    expect(button(RegExp('change the period')), findsNothing);
    await tap(tester, '7 days');
    expect(words('Spent in the last 7 days'), findsOneWidget);
    // Beside the numbers, not below them, and the entries of what is picked above what is coming.
    expect(tester.getTopLeft(words('Latest')).dy, lessThan(tester.getTopLeft(words('7 days')).dy));
    expect(tester.getTopLeft(words('Latest')).dy, lessThan(tester.getTopLeft(words('Coming up')).dy));
  });

  testWidgets('Activity opens an entry beside the list, and another in its place', (tester) async {
    await _openOnComputer(tester);
    await _menu(tester, 'Activity');
    final first = _open(tester);
    await tap(tester, RegExp('^Shwapno, Food, ৳1,860'));
    expect(_open(tester), isNot(first));
    expect(button('Back'), findsNothing);
    expect(find.byType(SearchField), findsOneWidget);
  });

  testWidgets('after deleting the open entry, the first one is open again', (tester) async {
    await _openOnComputer(tester);
    await _menu(tester, 'Activity');
    final deleted = _open(tester);
    await scrollTo(tester, button(RegExp('^Delete this entry')));
    await tap(tester, RegExp('^Delete this entry'));
    expect(_open(tester), isNot(deleted));
    await tap(tester, 'Undo');
    expect(tester.takeException(), isNull);
  });

  testWidgets('an account is open beside the list, with a way back from its entries', (tester) async {
    await _openOnComputer(tester);
    await _menu(tester, 'Accounts');
    await tap(tester, RegExp('^BRAC card,'));
    expect(words('You owe on BRAC card'), findsOneWidget);
    final entry = find.descendant(of: find.byType(AccountPage), matching: find.byType(EntryRow));
    final page = find.descendant(of: find.byType(AccountPage), matching: find.byType(Scrollable)).first;
    // The page builds what is further down only once it is near.
    for (var i = 0; i < 20 && entry.evaluate().isEmpty; i++) {
      await tester.drag(page, const Offset(0, -200));
      await tester.pump();
    }
    await tester.ensureVisible(entry.first);
    await tester.pumpAndSettle();
    await tester.tap(entry.first);
    await tester.pumpAndSettle();
    expect(find.byType(EntryPage), findsOneWidget);
    await tester.tap(button('Back'));
    await tester.pumpAndSettle();
    // Back on the card's page, still scrolled down to its entries.
    expect(find.byType(EntryPage), findsNothing);
    expect(entry, findsWidgets);
  });

  testWidgets('adding with the keyboard: digits, a name, digits again and Enter', (tester) async {
    await _openOnComputer(tester);
    await _menu(tester, 'Add an entry');
    expect(button('Erase'), findsNothing);
    await _type(tester, [LogicalKeyboardKey.digit3, LogicalKeyboardKey.digit5, LogicalKeyboardKey.digit9]);
    await _type(tester, [LogicalKeyboardKey.backspace]);
    expect(words('৳35'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), 'Tea stall');
    await _type(tester, [LogicalKeyboardKey.digit7]);
    expect(words('৳35'), findsOneWidget, reason: 'digits in the name are not the amount');
    // A click beside the box gives the digits back to the amount.
    await tester.tap(words('You spent'));
    await tester.pumpAndSettle();
    await _type(tester, [LogicalKeyboardKey.digit0]);
    expect(words('৳350'), findsOneWidget);
    await _type(tester, [LogicalKeyboardKey.enter]);
    expect(find.byType(AddEntry), findsNothing);
    expect(button(RegExp('^Tea stall.*৳350')), findsOneWidget);
  });

  testWidgets('Escape closes a small window, and a click beside it does not', (tester) async {
    await _openOnComputer(tester);
    await _menu(tester, 'Add an entry');
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.byType(AddEntry), findsOneWidget);
    await _type(tester, [LogicalKeyboardKey.escape]);
    expect(find.byType(AddEntry), findsNothing);
  });

  testWidgets('Settings opens each setting beside the list', (tester) async {
    await _openOnComputer(tester);
    await _menu(tester, 'Settings');
    expect(find.byType(AccountSettingsPage), findsOneWidget);
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(button(RegExp('^Inbox, ')), findsOneWidget, reason: 'only the menu has it');
    await tap(tester, RegExp('^Appearance'));
    expect(find.byType(AccountSettingsPage), findsNothing);
    expect(button('Back'), findsNothing);
    await tap(tester, RegExp('^Your own colours'));
    await tap(tester, 'Back');
    expect(find.byType(AppearancePage), findsOneWidget);
  });

  testWidgets('Months has two columns, and the entries behind a number open in Activity', (tester) async {
    await _openOnComputer(tester);
    await _menu(tester, 'Months');
    final (left, right) = (tester.getTopLeft(words('Day by day')), tester.getTopLeft(words('What changed')));
    expect(left.dy, right.dy);
    expect(left.dx, lessThan(right.dx));
    await tap(tester, RegExp('^Food, '));
    expect(find.byType(ActivityScreen), findsOneWidget);
  });

  testWidgets('a tablet keeps the number keys', (tester) async {
    await openApp(tester, size: const Size(1180, 820));
    await _menu(tester, 'Add an entry');
    expect(button('Erase'), findsOneWidget);
    await tester.tap(button('5'));
    await tester.pumpAndSettle();
    expect(words('৳5'), findsOneWidget);
  });

  testWidgets('a window that becomes narrow keeps the search, and shows pages with a way back', (tester) async {
    await _openOnComputer(tester);
    await _menu(tester, 'Activity');
    await tester.enterText(find.byType(EditableText), 'Shwapno');
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(390, 844) * 2;
    await tester.pumpAndSettle();
    expect(find.byType(BottomBar), findsOneWidget);
    expect(find.text('Shwapno'), findsWidgets);
    expect(find.byType(EntryPage), findsNothing);

    tester.view.physicalSize = _computer * 2;
    await tester.pumpAndSettle();
    expect(find.byType(EntryPage), findsOneWidget);
    await _menu(tester, 'Settings');
    tester.view.physicalSize = const Size(390, 844) * 2;
    await tester.pumpAndSettle();
    expect(words('Settings'), findsOneWidget);
    await tester.tap(button('Back'));
    await tester.pumpAndSettle();
    expect(words('৳1,25,500'), findsOneWidget);
  });

  testWidgets('someone with no entries yet has nothing to open', (tester) async {
    await openApp(tester, data: empty, size: _computer, device: DeviceKind.computer);
    await _menu(tester, 'Activity');
    expect(words('Nothing to open yet'), findsOneWidget);
    await _menu(tester, 'Accounts');
    expect(words('Nothing to open yet'), findsOneWidget);
  });

  group('the Inbox', () {
    final notSetUp = december.copyWith(
      accounts: [
        for (final account in december.accounts)
          if (['bKash', 'EBL card'].contains(account.name))
            Account(name: account.name, kind: account.kind, amount: null, updatedBy: account.updatedBy)
          else
            account,
      ],
    );

    testWidgets('has the message of the first question open beside it', (tester) async {
      await _openOnComputer(tester);
      await _menu(tester, 'Inbox');
      final first = december.openQuestions.first.id;
      expect(tester.widget<QuestionPage>(find.byType(QuestionPage)).id, first);
      expect(find.byType(InboxScreen), findsOneWidget);
      await tap(tester, 'Food, Spent');
      expect(tester.widget<QuestionPage>(find.byType(QuestionPage)).id, december.openQuestions[1].id);
      expect(find.text('Food, −৳640'), findsNWidgets(2), reason: 'in the list and under the next question');
    });

    testWidgets('opens the setup list, and the amounts, beside the questions', (tester) async {
      await _openOnComputer(tester, data: notSetUp);
      await _menu(tester, 'Inbox');
      await tap(tester, RegExp('^Finish setting up'));
      expect(find.byType(FinishSetupPage), findsOneWidget);
      expect(find.byType(InboxScreen), findsOneWidget);
      await tap(tester, RegExp('^Check'));
      expect(find.byType(StartingAmountsPage), findsOneWidget);
      expect(find.byType(InboxScreen), findsOneWidget);
    });

    testWidgets('keeps setup in reach on every size', (tester) async {
      for (final (size, scale) in _wide) {
        await openApp(tester, data: notSetUp, size: size, textScale: scale, device: DeviceKind.computer);
        await _menu(tester, 'Inbox');
        await tap(tester, RegExp('^Finish setting up'));
        await tap(tester, RegExp('^Check'));
        expect(find.byType(StartingAmountsPage), findsOneWidget, reason: '$size');
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group('nothing runs out of space', () {
    for (final look in [LookName.sumbeam, LookName.bold]) {
      for (final (size, scale) in _wide) {
        for (final (name, data) in [('December', december), ('crowded', crowded)]) {
          testWidgets('$name, ${look.name}, $size, text $scale times as large', (tester) async {
            await openApp(tester, data: data, look: look, size: size, textScale: scale);
            for (final view in ['Income', 'Both', 'Spent']) {
              await tap(tester, view);
            }
            await tap(tester, '7 days');
            for (final tab in ['Activity', 'Accounts', 'Months', 'Inbox', 'Settings']) {
              await _menu(tester, tab);
              await tester.drag(find.byType(Scrollable).last, const Offset(0, -900));
              await tester.pumpAndSettle();
            }
            await _menu(tester, 'Add an entry');
            await tester.tap(button('Moved'));
            await tester.pumpAndSettle();
            await tap(tester, RegExp('^Date'));
          });
        }
      }
    }
  });

  testWidgets('everything tappable is large enough and has a name', (tester) async {
    await openApp(tester, size: const Size(1180, 820));
    for (final tab in ['Activity', 'Accounts']) {
      await _menu(tester, tab);
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    }
  });
}
