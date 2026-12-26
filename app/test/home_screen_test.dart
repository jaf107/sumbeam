import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/home/home_data.dart';
import 'package:sumbeam/look/looks.dart';
import 'package:sumbeam/look/words.dart';
import 'package:sumbeam/made_up/december.dart';
import 'package:sumbeam/money/account.dart';
import 'package:sumbeam/money/coming_up.dart';
import 'package:sumbeam/money/days.dart';
import 'package:sumbeam/money/entry.dart';
import 'package:sumbeam/money/taka.dart';

import 'support.dart';

/// Finds something to tap the way a screen reader does.
Finder _button(Pattern label) => find.bySemanticsLabel(label);

Finder _words(String text) => find.byWidgetPredicate((w) => w is Words && w.text == text);

Future<void> _tap(WidgetTester tester, Pattern label) async {
  // To the middle, since the top line and the bottom bar cover the edges.
  await Scrollable.ensureVisible(tester.element(_button(label)), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(_button(label));
  await tester.pumpAndSettle();
}

final _empty = HomeData(today: december.today, accounts: const [], entries: const [], comingUp: const []);

/// Long names, huge amounts, a problem and a missing amount, all at once.
final _crowded = HomeData(
  today: day(2027, 1, 31),
  invested: taka(98765432),
  waitingInInbox: 120,
  problem: 'Gmail stopped working, so new bank emails don’t arrive',
  accounts: [
    Account(name: 'Shahjalal Islami Bank', kind: AccountKind.bank, amount: taka(123456789)),
    const Account(name: 'Rocket', kind: AccountKind.mobileWallet, amount: null),
    Account(name: 'bKash', kind: AccountKind.mobileWallet, amount: taka(50)),
    Account(name: 'Cash', kind: AccountKind.cash, amount: taka(1)),
  ],
  comingUp: [
    ComingUp(
      name: 'Apartment service charge and parking',
      kind: ComingKind.bill,
      day: day(2027, 2, 1),
      amount: taka(987654321),
      icon: iconForCategory('Bills'),
    ),
    ComingUp(
      name: 'Salary',
      kind: ComingKind.income,
      day: day(2027, 2, 5),
      amount: taka(95000),
      icon: iconForCategory('Bills'),
    ),
  ],
  entries: [
    for (var i = 1; i <= 31; i++)
      Entry(
        id: '$i',
        kind: i % 9 == 0 ? EntryKind.income : EntryKind.spent,
        day: day(2027, 1, i),
        name: 'A shop with a very long name number $i',
        category: ['খাবার ও বাজার', 'Household', 'Gas and service charge', 'Learning', 'Fun'][i % 5],
        amount: taka(i == 20 ? 45000000 : i * 1234),
      ),
  ],
);

void main() {
  setUpAll(loadFonts);
  WidgetController.hitTestWarningShouldBeFatal = true;

  testWidgets('shows the numbers', (tester) async {
    await openApp(tester);
    for (final text in ['৳125,500', '৳43,550', '৳1,850 less than Nov', '12 Dec, ৳7,200', '−৳18,000', '+৳95,000']) {
      expect(_words(text), findsOneWidget, reason: text);
    }
  });

  testWidgets('a category, a shop, and the way back', (tester) async {
    await openApp(tester);
    await _tap(tester, RegExp('^Food'));
    expect(_words('Food in December'), findsOneWidget);
    await _tap(tester, RegExp('^Shwapno, .* percent'));
    expect(_words('Shwapno in December'), findsOneWidget);
    // Android's back button does the same as the arrow.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_words('Food in December'), findsOneWidget);
    await _tap(tester, 'Show everything');
    expect(_words('Spent in December'), findsOneWidget);
  });

  testWidgets('a day is picked by tapping or sliding', (tester) async {
    await openApp(tester);
    final chart = _button('Choose a day');
    final place = tester.getRect(chart);
    Offset over(int date) => Offset(place.left + place.width * (date - 0.5) / 31, place.top + 40);
    await tester.tapAt(over(12));
    await tester.pumpAndSettle();
    expect(_words('Spent on 12 December'), findsOneWidget);
    expect(_words('2 entries'), findsOneWidget);

    final finger = await tester.startGesture(over(12));
    await finger.moveTo(over(9));
    await finger.moveTo(over(5));
    await finger.up();
    await tester.pumpAndSettle();
    expect(_words('Spent on 5 December'), findsOneWidget);

    // Days that haven't happened give today.
    await tester.tapAt(over(30));
    await tester.pumpAndSettle();
    expect(_words('Spent today'), findsOneWidget);
  });

  testWidgets('a screen reader can move through the days', (tester) async {
    await openApp(tester);
    final chart = tester.getSemantics(_button('Choose a day'));
    expect(chart.value, '25 December, 2,080 taka spent');
    tester.semantics.performAction(find.semantics.byLabel('Choose a day'), SemanticsAction.decrease);
    await tester.pumpAndSettle();
    expect(_words('Spent on 24 December'), findsOneWidget);
  });

  testWidgets('the period is changed from the title', (tester) async {
    await openApp(tester);
    await _tap(tester, RegExp('change the period'));
    await _tap(tester, 'Last 7 days');
    expect(_words('Spent in the last 7 days'), findsOneWidget);
    expect(_words('Wed'), findsOneWidget);
  });

  testWidgets('the split opens, and Invested stays out of the total', (tester) async {
    await openApp(tester);
    await _tap(tester, RegExp('Show the amounts'));
    expect(_words('৳118,150'), findsOneWidget);
    expect(_words('not in this total'), findsOneWidget);
    expect(_words('৳125,500'), findsOneWidget);
  });

  testWidgets('scrolling keeps the total in sight', (tester) async {
    await openApp(tester);
    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(_words('৳125,500').hitTestable(), findsOneWidget);
  });

  testWidgets('a new account has no cards and says what will come', (tester) async {
    await openApp(tester, data: _empty);
    expect(_words('৳0'), findsNWidgets(2));
    expect(find.text('Your days and categories show here after your first entry.'), findsOneWidget);
    expect(_words('Coming up'), findsNothing);
    expect(_words('Latest'), findsNothing);
  });

  // A widget test fails by itself when anything is drawn outside its box.
  group('nothing runs out of space', () {
    for (final look in [LookName.sumbeam, LookName.bold]) {
      for (final (size, scale) in [
        (const Size(320, 568), 1.0),
        (const Size(320, 568), 2.0),
        (const Size(390, 844), 1.35),
        (const Size(430, 932), 3.1),
        (const Size(1024, 768), 1.0),
      ]) {
        testWidgets('${look.name}, ${size.width.round()} wide, text $scale times as large', (tester) async {
          await openApp(tester, data: _crowded, look: look, size: size, textScale: scale);
          await _tap(tester, RegExp('Show the amounts'));
          for (final view in ['Income', 'Both', 'Spent']) {
            await _tap(tester, view);
          }
          await _tap(tester, RegExp('change the period'));
          await _tap(tester, 'Last 7 days');
          for (final view in ['Income', 'Both']) {
            await _tap(tester, view);
          }
        });
      }
    }
  });

  testWidgets('everything tappable is large enough and has a name', (tester) async {
    // One entry gives one large tile. Tiles for small amounts are allowed to be lower.
    final oneEntry = HomeData(
      today: december.today,
      waitingInInbox: 2,
      problem: 'Gmail stopped working',
      accounts: december.accounts,
      comingUp: december.comingUp,
      entries: [december.entries.lastWhere((e) => e.kind == EntryKind.spent)],
    );
    await openApp(tester, data: oneEntry, size: const Size(390, 1400));
    await _tap(tester, RegExp('Show the amounts'));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
  });
}
