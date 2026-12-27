import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/made_up/december.dart';
import 'package:sumbeam/money/days.dart';
import 'package:sumbeam/money/entry.dart';
import 'package:sumbeam/money/my_money.dart';
import 'package:sumbeam/money/taka.dart';
import 'package:sumbeam/months/month_numbers.dart';

import 'support.dart';

Entry _entry(DateTime day, int amount, {String category = 'Food', EntryKind kind = EntryKind.spent}) => Entry(
  id: '$day$category$amount',
  kind: kind,
  day: day,
  name: category,
  category: category,
  amount: taka(amount),
  account: 'Cash',
);

MonthNumbers _numbers(List<Entry> entries, {DateTime? today, DateTime? month}) => MonthNumbers(
  MyMoney(today: today ?? day(2026, 12, 25), accounts: const [], entries: entries),
  month: month,
);

void main() {
  setUpAll(loadFonts);

  test('this month is compared with the same days of the month before', () {
    final numbers = _numbers([
      _entry(day(2026, 11, 3), 1000),
      _entry(day(2026, 11, 28), 9000),
      _entry(day(2026, 12, 3), 1500),
    ]);
    expect(numbers.title, 'You’ve spent ৳500 more than by 25 November');
    expect(numbers.subtitle, 'Mostly Food, ৳500 more.');
  });

  test('an older month is compared with the whole month before', () {
    final numbers = _numbers([
      _entry(day(2026, 10, 2), 3000),
      _entry(day(2026, 11, 3), 1000),
      _entry(day(2026, 11, 28), 1500, category: 'Fun'),
    ], month: day(2026, 11, 1));
    expect(numbers.title, 'You spent ৳500 less than in October');
    expect(numbers.subtitle, 'Mostly Food, ৳2,000 less.');
    expect(numbers.changes.map((c) => c.detail), ['৳1,000 now, was ৳3,000', '৳1,500 now, nothing then']);
  });

  test('on the last day of a short month, the whole month before counts', () {
    final numbers = _numbers([
      _entry(day(2027, 1, 1), 1000),
      _entry(day(2027, 1, 31), 1000),
      _entry(day(2027, 2, 1), 500),
    ], today: day(2027, 2, 28));
    expect(numbers.title, 'You’ve spent ৳1,500 less than in January');
  });

  test('a month Sumbeam saw only the end of isn’t compared', () {
    final numbers = _numbers([_entry(day(2026, 11, 26), 1000), _entry(day(2026, 12, 3), 1500)]);
    expect(numbers.before, isNull);
    expect(numbers.title, 'You’ve spent ৳1,500 so far');
  });

  test('without entries there is one month and nothing to compare', () {
    final numbers = _numbers(const []);
    expect(numbers.months, hasLength(1));
    expect(numbers.subtitle, 'From next month, Sumbeam shows what changed.');
    expect(numbers.running.last, 0);
  });

  test('money moved between own accounts counts nowhere', () {
    final numbers = _numbers([_entry(day(2026, 12, 3), 5000, kind: EntryKind.moved)]);
    expect((numbers.total.income, numbers.total.spent), (0, 0));
  });

  test('what is usually kept leaves out this month', () {
    final numbers = _numbers([
      _entry(day(2026, 10, 1), 50000, kind: EntryKind.income),
      _entry(day(2026, 11, 1), 30000, kind: EntryKind.income),
      _entry(day(2026, 12, 1), 90000),
    ]);
    expect(numbers.usuallyKept, taka(40000));
  });

  testWidgets('looks back from Activity, picks a month and returns to the entries', (tester) async {
    await openApp(tester);
    await tap(tester, 'Activity');
    await tap(tester, 'Look back at other months');
    expect(find.textContaining('You’ve spent'), findsOneWidget);
    await tap(tester, 'Nov');
    expect(find.text('You spent ৳59,840 in November'), findsOneWidget);
    await tap(tester, 'Dec');
    await scrollTo(tester, button(RegExp('^Household,')));
    await tap(tester, RegExp('^Household,'));
    expect(find.text('Household'), findsWidgets);
  });

  testWidgets('every page fits every window', (tester) async {
    for (final (size, text) in windows) {
      for (final data in [december, crowded, empty]) {
        await openApp(tester, data: data, size: size, textScale: text);
        await tap(tester, 'Activity');
        await tap(tester, 'Look back at other months');
        await tester.drag(find.byType(Scrollable).last, const Offset(0, -900));
        await tester.pumpAndSettle();
        await tester.drag(find.byType(Scrollable).last, const Offset(0, -2000));
        await tester.pumpAndSettle();
        await tester.pumpWidget(const SizedBox());
      }
    }
  });
}
