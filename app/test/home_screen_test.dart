import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/money/my_money.dart';
import 'package:sumbeam/money/source.dart';
import 'package:sumbeam/look/looks.dart';
import 'package:sumbeam/made_up/december.dart';
import 'package:sumbeam/made_up/questions.dart';
import 'package:sumbeam/money/entry.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);
  WidgetController.hitTestWarningShouldBeFatal = true;

  testWidgets('shows the numbers', (tester) async {
    await openApp(tester);
    for (final text in ['৳1,25,500', '৳43,550', '৳1,850 less than Nov', '12 Dec, ৳7,200', '−৳18,000', '+৳95,000']) {
      expect(words(text), findsOneWidget, reason: text);
    }
  });

  testWidgets('a category, a shop, and the way back', (tester) async {
    await openApp(tester);
    await tap(tester, RegExp('^Food'));
    expect(words('Food in December'), findsOneWidget);
    await tap(tester, RegExp('^Shwapno, .* percent'));
    expect(words('Shwapno in December'), findsOneWidget);
    // Android's back button does the same as the arrow.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(words('Food in December'), findsOneWidget);
    await tap(tester, 'Show everything');
    expect(words('Spent in December'), findsOneWidget);
  });

  testWidgets('a day is picked by tapping or sliding', (tester) async {
    await openApp(tester);
    final chart = button('Choose a day');
    final place = tester.getRect(chart);
    Offset over(int date) => Offset(place.left + place.width * (date - 0.5) / 31, place.top + 40);
    await tester.tapAt(over(12));
    await tester.pumpAndSettle();
    expect(words('Spent on 12 December'), findsOneWidget);
    expect(words('2 entries'), findsOneWidget);

    final finger = await tester.startGesture(over(12));
    await finger.moveTo(over(9));
    await finger.moveTo(over(5));
    await finger.up();
    await tester.pumpAndSettle();
    expect(words('Spent on 5 December'), findsOneWidget);

    // Days that haven't happened give today.
    await tester.tapAt(over(30));
    await tester.pumpAndSettle();
    expect(words('Spent today'), findsOneWidget);
  });

  testWidgets('a screen reader can move through the days', (tester) async {
    await openApp(tester);
    final chart = tester.getSemantics(button('Choose a day'));
    expect(chart.value, '25 December, 2,080 taka spent');
    tester.semantics.performAction(find.semantics.byLabel('Choose a day'), SemanticsAction.decrease);
    await tester.pumpAndSettle();
    expect(words('Spent on 24 December'), findsOneWidget);
  });

  testWidgets('the period is changed from the title', (tester) async {
    await openApp(tester);
    await tap(tester, RegExp('change the period'));
    await tap(tester, 'Last 7 days');
    expect(words('Spent in the last 7 days'), findsOneWidget);
    expect(words('Wed'), findsOneWidget);
  });

  testWidgets('the split opens, and Invested stays out of the total', (tester) async {
    await openApp(tester);
    await tap(tester, RegExp('Show the amounts'));
    expect(words('৳1,18,150'), findsOneWidget);
    expect(words('not in this total'), findsOneWidget);
    expect(words('৳1,25,500'), findsOneWidget);
  });

  testWidgets('scrolling keeps the total in sight', (tester) async {
    await openApp(tester);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(words('৳1,25,500').hitTestable(), findsOneWidget);
  });

  testWidgets('a new account has no cards and says what will come', (tester) async {
    await openApp(tester, data: empty);
    expect(words('৳0'), findsNWidgets(2));
    expect(find.text('Your days and categories show here after your first entry.'), findsOneWidget);
    expect(words('Coming up'), findsNothing);
    expect(words('Latest'), findsNothing);
  });

  group('nothing runs out of space', () {
    for (final look in [LookName.sumbeam, LookName.bold]) {
      for (final (size, scale) in windows) {
        testWidgets('${look.name}, ${size.width.round()} wide, text $scale times as large', (tester) async {
          await openApp(tester, data: crowded, look: look, size: size, textScale: scale);
          await tap(tester, RegExp('Show the amounts'));
          for (final view in ['Income', 'Both', 'Spent']) {
            await tap(tester, view);
          }
          await tap(tester, RegExp('change the period'));
          await tap(tester, 'Last 7 days');
          for (final view in ['Income', 'Both']) {
            await tap(tester, view);
          }
        });
      }
    }
  });

  testWidgets('everything tappable is large enough and has a name', (tester) async {
    // One entry gives one large tile. Tiles for small amounts are allowed to be lower.
    final oneEntry = MyMoney(
      today: december.today,
      questions: rareQuestions,
      sources: const [Source(kind: SourceKind.gmail, state: SourceState.stopped, latest: '')],
      accounts: december.accounts,
      bills: december.bills,
      expected: december.expected,
      entries: [december.entries.lastWhere((e) => e.kind == EntryKind.spent)],
    );
    await openApp(tester, data: oneEntry, size: const Size(390, 1400));
    await tap(tester, RegExp('Show the amounts'));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
  });
}
