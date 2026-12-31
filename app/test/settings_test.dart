import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/look/looks.dart';
import 'package:sumbeam/look/telling_apart.dart';
import 'package:sumbeam/made_up/december.dart';
import 'package:sumbeam/money/categories.dart';
import 'package:sumbeam/money/entry.dart';
import 'package:sumbeam/money/source.dart';
import 'package:sumbeam/settings/entries_file.dart';
import 'package:sumbeam/settings/settings.dart';
import 'package:sumbeam/setup/device_kind.dart';

import 'support.dart';

Future<void> _openSettings(WidgetTester tester) => tap(tester, 'Settings and your account');

Future<void> _press(WidgetTester tester, Pattern label) async {
  await tester.tap(button(label));
  await tester.pumpAndSettle();
}

Future<void> _back(WidgetTester tester) async {
  await tester.tap(button('Back'));
  await tester.pumpAndSettle();
  await tester.drag(find.byType(Scrollable).last, const Offset(0, 5000));
  await tester.pumpAndSettle();
}

/// Every group in Settings, and the pages behind it.
const _groups = {
  'Account': ['Delete my account'],
  'Email and SMS': ['Gmail', 'Read emails from', 'SMS'],
  'Your money': ['Salary day', 'Monthly bills', 'Categories', 'Halal or Regular'],
  'Reminders': <String>[],
  'Appearance': ['Your own colours', 'Account icons'],
  'Privacy and security': ['What Sumbeam keeps'],
};

void main() {
  setUpAll(loadFonts);
  WidgetController.hitTestWarningShouldBeFatal = true;

  group('the spreadsheet file', () {
    test('has one line for each entry', () {
      final lines = entriesFile(december).trim().split('\r\n');
      expect(lines, hasLength(december.entries.length + 1));
      expect(lines[1], '2026-12-25,Spent,"Pathao","Transport",220.00,0.00,"bKash","",""');
    });

    test('keeps quotes and commas in one cell, and never holds a formula', () {
      final entry = Entry(
        id: '1',
        kind: EntryKind.spent,
        day: december.today,
        name: '=HYPERLINK("http://example.com")',
        category: 'Food, "home"',
        amount: 12345,
        account: '+880',
      );
      final line = entriesFile(december.copyWith(entries: [entry])).split('\r\n')[1];
      expect(line, contains('"\'=HYPERLINK(""http://example.com"")"'));
      expect(line, contains('"Food, ""home""",123.45'));
      expect(line, contains('"\'+880"'));
    });
  });

  group('colours', () {
    test('the same hues give the theme itself', () {
      for (final name in LookName.values) {
        for (final dark in [true, false]) {
          final own = lookFor(name, dark: dark, own: huesOf(name));
          final theme = lookFor(name, dark: dark);
          expect(own.main.color, theme.main.color);
          expect(own.income.map((f) => f.color), theme.income.map((f) => f.color));
          expect(own.spending.map((f) => f.color), theme.spending.map((f) => f.color));
        }
      }
    });

    test('every theme’s income and spending can be told apart', () {
      for (final name in LookName.values) {
        for (final dark in [true, false]) {
          final look = lookFor(name, dark: dark);
          final difference = differenceBetween(look.income[1].color, look.spending[1].color);
          expect(difference, isNot(Difference.same), reason: '$name, dark: $dark');
        }
      }
    });

    test('equal colours are called the same', () {
      const color = Color(0xff9c1f29);
      expect(differenceBetween(color, color), Difference.same);
    });
  });

  test('a question that is turned off is not asked', () {
    final later = december.copyWith(settings: const Settings(asksAboutCash: false, asksWorth: false));
    expect(later.cashToCount, isNull);
    expect(later.worthToCheck, isEmpty);
  });

  testWidgets('a lost phone can be signed out, but not the one in use', (tester) async {
    await openApp(tester);
    await _openSettings(tester);
    await tap(tester, RegExp('^Account, '));
    expect(find.text('This one, in use now'), findsOneWidget);
    await tap(tester, RegExp('^iPhone'));
    expect(button('Sign it out'), findsNothing);
    await tap(tester, RegExp('^Mac'));
    await tap(tester, 'Sign it out');
    expect(words('Mac is signed out'), findsOneWidget);
    expect(button(RegExp('^Mac,')), findsNothing);
  });

  testWidgets('the first page of Settings fits on a phone, and says when something stopped', (tester) async {
    const stopped = Source(kind: SourceKind.gmail, state: SourceState.stopped, latest: 'today', since: '23 December');
    await openApp(tester, data: december.copyWith(sources: const [stopped]));
    await _openSettings(tester);
    expect(button('Email and SMS, Gmail needs you'), findsOneWidget);
    expect(tester.getBottomLeft(button(RegExp('^Privacy and security'))).dy, lessThan(740));
    await tap(tester, RegExp('^Email and SMS'));
    expect(button('Gmail, Nothing since 23 December'), findsOneWidget);
    expect(button(RegExp('^Read emails from')), findsNothing);
  });

  testWidgets('the Android app offers no Gmail it can\'t connect, but shows one that stopped', (tester) async {
    const off = Source(kind: SourceKind.gmail, state: SourceState.turnedOff, latest: '', since: '');
    androidApp();
    await openApp(
      tester,
      data: december.copyWith(sources: const [off]),
      device: DeviceKind.android,
    );
    await _openSettings(tester);
    await tap(tester, RegExp('^Email and SMS'));
    expect(button(RegExp('^Gmail')), findsNothing);
    expect(button(RegExp('^SMS')), findsWidgets);
    await tester.pumpWidget(const SizedBox());

    const stopped = Source(kind: SourceKind.gmail, state: SourceState.stopped, latest: 'today', since: '23 December');
    await openApp(
      tester,
      data: december.copyWith(sources: const [stopped]),
      device: DeviceKind.android,
    );
    // Nothing asks the person to reconnect what this app can't reconnect: not Home, the Inbox or Settings.
    expect(find.text('Gmail stopped working'), findsNothing);
    await tap(tester, RegExp('^Inbox'));
    expect(find.text('Gmail stopped working'), findsNothing);
    await tap(tester, 'Back');
    await _openSettings(tester);
    expect(button('Email and SMS, Gmail needs you'), findsNothing);
    await tap(tester, RegExp('^Email and SMS'));
    await tap(tester, 'Gmail, Nothing since 23 December');
    expect(button('Reconnect'), findsNothing);
    expect(button(RegExp('^Disconnect Gmail')), findsOneWidget);
  });

  testWidgets('a theme is chosen, and Undo brings the old one back', (tester) async {
    await openApp(tester);
    await _openSettings(tester);
    await tap(tester, RegExp('^Appearance'));
    await tap(tester, RegExp('^Bold'));
    expect(words('Bold is on'), findsOneWidget);
    expect(find.text('For Bold: income, spending and buttons'), findsOneWidget);
    await _press(tester, 'Undo');
    expect(find.text('For Sumbeam: income, spending and buttons'), findsOneWidget);
  });

  testWidgets('own colours that look the same can’t be used, until they are fixed', (tester) async {
    await openApp(tester);
    await _openSettings(tester);
    await tap(tester, RegExp('^Appearance'));
    await tap(tester, RegExp('^Your own colours'));
    await tap(tester, 'Blue');
    await tap(tester, 'Spending');
    await tap(tester, 'Blue');
    expect(find.text('Income and spending look the same'), findsOneWidget);
    expect(button('Use these colours'), findsNothing);
    await tap(tester, 'Pick the opposite for income');
    await tap(tester, 'Use these colours');
    expect(words('Your colours are on'), findsOneWidget);
    await tap(tester, RegExp('^Go back to Sumbeam’s colours'));
    expect(button(RegExp('^Go back to')), findsNothing);
  });

  testWidgets('every category says what goes in it, where it is picked and in Settings', (tester) async {
    await openApp(tester);
    await _press(tester, 'Add an entry');
    await _press(tester, RegExp('^Category'));
    for (final MapEntry(key: name, value: help) in categoryHelp.entries) {
      expect(button(name), findsOneWidget);
      expect(find.text(help, skipOffstage: false), findsOneWidget, reason: name);
    }
    expect(categoryHelp.keys, categories, reason: 'every built-in category has a help line');
    await tester.pumpWidget(const SizedBox());
    await openApp(tester);
    await _openSettings(tester);
    await tap(tester, RegExp('^Your money'));
    await tap(tester, RegExp('^Categories'));
    expect(words('Spent this month'), findsOneWidget);
    expect(find.textContaining('Home groceries', skipOffstage: false), findsOneWidget);
  });

  testWidgets('every kind of money in says what it is, and one the person added before shows once', (tester) async {
    await openApp(tester);
    await _press(tester, 'Add an entry');
    await _press(tester, 'Received');
    await _press(tester, RegExp('^Kind'));
    for (final MapEntry(key: name, value: help) in incomeKindHelp.entries) {
      expect(find.text(help, skipOffstage: false), findsOneWidget, reason: name);
    }
    expect(incomeKindHelp.keys, incomeKinds.keys, reason: 'every built-in kind has a help line');
    for (final kind in ['Side income', 'Insurance claim', 'Scholarship']) {
      expect(incomeKinds.keys, contains(kind), reason: 'T5');
    }
    final own = december.copyWith(settings: december.settings.copyWith(ownIncomeKinds: ['scholarship', 'Freelance']));
    expect(own.incomeKinds.where((k) => k.toLowerCase() == 'scholarship'), ['Scholarship']);
    expect(own.incomeKinds.last, 'Freelance');
  });

  testWidgets('a new category can be chosen for an entry', (tester) async {
    await openApp(tester);
    await _openSettings(tester);
    await tap(tester, RegExp('^Your money'));
    await tap(tester, RegExp('^Categories'));
    await scrollTo(tester, button(RegExp('^Add a category')));
    await tap(tester, RegExp('^Add a category'));
    await tester.enterText(find.byType(EditableText), 'food');
    await tester.pumpAndSettle();
    expect(words('You already have this one.'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), 'Pets');
    await tester.pumpAndSettle();
    await _press(tester, 'Add');
    await backToTabs(tester);
    await _press(tester, 'Add an entry');
    await _press(tester, RegExp('^Category'));
    expect(button('Pets'), findsOneWidget);
  });

  testWidgets('Google can be connected and disconnected, and the email always stays', (tester) async {
    await openApp(tester);
    await _openSettings(tester);
    await tap(tester, RegExp('^Account, '));
    await tap(tester, RegExp('^Google, Not connected'));
    await _press(tester, 'Continue to Google');
    expect(words('Google is connected'), findsOneWidget);
    await tap(tester, RegExp('^Email'));
    expect(find.text('Your email always works'), findsOneWidget);
    await _press(tester, 'OK');
    await tap(tester, RegExp('^Google, Connected'));
    await _press(tester, 'Disconnect');
    expect(button(RegExp('^Google, Not connected')), findsOneWidget);
  });

  testWidgets('Gmail that stopped shows on Home and in the Inbox, until it is connected again', (tester) async {
    const stopped = Source(kind: SourceKind.gmail, state: SourceState.stopped, latest: 'today', since: '23 December');
    await openApp(tester, data: december.copyWith(sources: const [stopped]));
    await tap(tester, 'Inbox, 6 waiting');
    await tap(tester, 'Reconnect');
    await tap(tester, 'Reconnect');
    expect(words('Gmail is working'), findsOneWidget);
    await tap(tester, RegExp('^Disconnect Gmail'));
    await _press(tester, 'Disconnect');
    expect(words('Gmail isn’t connected'), findsOneWidget);
    await backToTabs(tester);
    expect(button('Inbox, 5 waiting'), findsOneWidget);
  });

  testWidgets('Check now says when Gmail was checked, and what came of it', (tester) async {
    await openApp(tester);
    await _openSettings(tester);
    await tap(tester, RegExp('^Email and SMS'));
    expect(button('Last checked, Today, 2:40 pm, Check now'), findsOneWidget);
    await tap(tester, RegExp('^Last checked'));
    expect(find.text('Nothing new in Gmail'), findsOneWidget);
  });

  testWidgets('a period is read again, never from before the start day', (tester) async {
    await openApp(tester);
    await _openSettings(tester);
    await tap(tester, RegExp('^Email and SMS'));
    await tap(tester, RegExp('^Read a period again'));
    expect(button('The last 90 days, 26 September'), findsOneWidget);
    expect(button(RegExp('^From a day, Back to 26 September')), findsOneWidget);
    await tap(tester, 'Read again');
    expect(find.text('Reading emails from 25 November again'), findsOneWidget);
    expect(button('Read again'), findsNothing, reason: 'the page closed');
  });

  testWidgets('going further back says how much it is, reads it, and says what came of it', (tester) async {
    await openApp(tester);
    await _openSettings(tester);
    await tap(tester, RegExp('^Email and SMS'));
    await tap(tester, 'Read emails from, 26 September, the last 90 days');
    expect(button(RegExp('^Read .* older')), findsNothing);
    await tap(tester, 'The last year, 25 December 2025');
    await scrollTo(tester, button('Read 550 older emails'));
    expect(find.textContaining('roughly 6 minutes'), findsOneWidget);
    await tap(tester, 'Read 550 older emails');
    expect(find.textContaining('0 of 550. About 6 minutes left.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.textContaining('300 of 550. About 3 minutes left.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(button('220 older entries added, 3 questions about them wait in Inbox'), findsOneWidget);
    await tap(tester, 'This month, 1 December');
    expect(find.textContaining('Entries you already have stay.'), findsOneWidget);
    await tap(tester, 'Use this date');
    await tap(tester, 'Back');
    expect(button('Read emails from, 1 December, this month'), findsOneWidget);
  });

  testWidgets('a start day can be picked, up to three years back', (tester) async {
    await openApp(tester);
    await _openSettings(tester);
    await tap(tester, RegExp('^Email and SMS'));
    await tap(tester, RegExp('^Read emails from'));
    await tap(tester, RegExp('^A date you pick'));
    for (var i = 0; i < 33; i++) {
      await _press(tester, 'Earlier month');
    }
    expect(button('Earlier month'), findsNothing);
    expect(button('24 December'), findsNothing);
    await _press(tester, '25 December');
    expect(button('A date you pick, 25 December 2023'), findsOneWidget);
  });

  testWidgets('reminders can be turned on, and the time changed', (tester) async {
    await openApp(tester);
    await _openSettings(tester);
    expect(find.text('3 of 4 on'), findsOneWidget);
    await tap(tester, RegExp('^Reminders'));
    expect(words('Made on this phone. Our server never sees them.'), findsOneWidget);
    await tap(tester, RegExp('^At'));
    await _press(tester, '9:00 am');
    expect(button('At, 9:00 am'), findsOneWidget);
    await tap(tester, RegExp('^A bank goes quiet'));
    await tester.tap(button('Back'));
    await tester.pumpAndSettle();
    expect(find.text('All on'), findsOneWidget);
  });

  group('nothing runs out of space', () {
    for (final look in [LookName.sumbeam, LookName.bold]) {
      for (final (size, scale) in windows) {
        testWidgets('${look.name}, ${size.width.round()} wide, text $scale times as large', (tester) async {
          await openApp(tester, look: look, size: size, textScale: scale);
          await _openSettings(tester);
          for (final MapEntry(key: group, value: rows) in _groups.entries) {
            await tap(tester, RegExp('^$group, '));
            for (final row in rows) {
              await scrollTo(tester, button(RegExp('^$row')));
              await tap(tester, RegExp('^$row'));
              if (row == 'Read emails from') {
                await tap(tester, RegExp('^The last year'));
                await scrollTo(tester, button(RegExp('^Read .* older')));
                await tap(tester, RegExp('^Read .* older'));
              }
              await _back(tester);
            }
            await _back(tester);
          }
        });
      }
    }
  });

  testWidgets('everything tappable is large enough and has a name', (tester) async {
    await openApp(tester);
    await _openSettings(tester);
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await tap(tester, RegExp('^Appearance'));
    await tap(tester, RegExp('^Your own colours'));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
  });
}
