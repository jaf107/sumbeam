import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/activity/activity_days.dart';
import 'package:sumbeam/home/home_choice.dart';
import 'package:sumbeam/home/home_numbers.dart';
import 'package:sumbeam/made_up/december.dart';
import 'package:sumbeam/money/days.dart';
import 'package:sumbeam/money/entry.dart';
import 'package:sumbeam/money/taka.dart';

List<String> _namesFor(ActivityChoice choice) => [
  for (final day in daysFor(december.entries, choice))
    for (final entry in day.entries) entry.name,
];

void main() {
  test('newest day first, and the entry added last first within a day', () {
    final days = daysFor(december.entries, const ActivityChoice());
    expect(days.first.day, december.today);
    for (var i = 1; i < days.length; i++) {
      expect(days[i].day.isBefore(days[i - 1].day), isTrue);
    }
    final christmasEve = days.firstWhere((d) => d.day == day(2026, 12, 24));
    expect([for (final e in christmasEve.entries) e.name], ['M S Enterprise', 'Chaldal']);
  });

  test('moved money is neither spent nor income', () {
    final cardBill = daysFor(december.entries, const ActivityChoice()).firstWhere((d) => d.day == day(2026, 12, 23));
    expect(cardBill.moved, taka(12000));
    expect(cardBill.income, 0);
    expect(cardBill.spent, isNot(greaterThanOrEqualTo(taka(12000))));
  });

  test('every month has its own top day, which searching does not change', () {
    final all = daysFor(december.entries, const ActivityChoice());
    final topDays = all.where((d) => d.shareOfTopDay == 1).map((d) => d.day.firstOfMonth);
    expect(topDays, [day(2026, 12, 1), day(2026, 11, 1)]);

    final found = daysFor(december.entries, const ActivityChoice(search: 'shwapno'));
    for (final some in found) {
      expect(some.shareOfTopDay, all.firstWhere((d) => d.day == some.day).shareOfTopDay);
    }
  });

  test('searches shops, categories, both accounts, days and amounts', () {
    expect(_namesFor(const ActivityChoice(search: ' SHWAPNO ')).toSet(), {'Shwapno'});
    expect(_namesFor(const ActivityChoice(search: 'transport')), isNotEmpty);
    expect(_namesFor(const ActivityChoice(search: 'trust bank')), ['Bank interest']);
    expect(_namesFor(const ActivityChoice(kind: EntryKind.moved, search: 'bkash')), ['bKash top-up']);
    expect(_namesFor(const ActivityChoice(search: '95000')).toSet(), {'Salary'});
    expect(_namesFor(const ActivityChoice(search: '95,000')).toSet(), {'Salary'});
    final fifth = daysFor(december.entries, const ActivityChoice(search: '5 December'));
    expect(fifth.map((d) => d.day), [day(2026, 12, 5)]);
    expect(_namesFor(const ActivityChoice(search: 'nothing like this')), isEmpty);
  });

  test('coming from Home shows the entries that Home counted', () {
    for (final home in [
      const HomeChoice(filters: [InCategory('Food'), AtShop('Shwapno')]),
      const HomeChoice(filters: [InCategory('Transport')]),
      HomeChoice(filters: [OnDay(day(2026, 12, 4))]),
      const HomeChoice(view: MoneyView.income),
    ]) {
      final numbers = HomeNumbers(december, home);
      final shown = daysFor(december.entries, ActivityChoice.fromHome(home)).expand((d) => d.entries).toSet();
      expect(shown, containsAll(numbers.entries));
    }
  });
}
