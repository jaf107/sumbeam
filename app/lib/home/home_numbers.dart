import '../money/days.dart';
import '../money/entry.dart';
import '../money/halal.dart';
import '../money/taka.dart';
import 'home_choice.dart';
import '../money/my_money.dart';

/// One day's bar in the chart.
class DayTotal {
  const DayTotal({required this.day, required this.spent, required this.income, required this.isLater});

  final DateTime day;
  final int spent;
  final int income;

  /// After today, so it can't have anything yet.
  final bool isLater;
}

/// One category, shop or source of income, and its total.
class Group {
  const Group({required this.name, required this.amount, this.smaller = const []});

  static const kept = 'Kept';

  final String name;
  final int amount;

  /// The names inside a "3 more" group.
  final List<String> smaller;
}

/// Works out everything Home shows in its spending section, from the entries and what the person chose.
/// There is no drawing here, so tests can check the numbers alone.
class HomeNumbers {
  HomeNumbers(this.data, this.choice);

  final MyMoney data;
  final HomeChoice choice;

  DateTime get today => data.today;
  bool get isBoth => choice.view == MoneyView.both;

  late final DateTime firstDay = switch (choice.period) {
    Period.month => today.firstOfMonth,
    Period.sevenDays => today.plusDays(-6),
    Period.thirtyDays => today.plusDays(-29),
  };
  late final DateTime lastDay = choice.period == Period.month ? today.lastOfMonth : today;

  /// Transfers and interest kept apart never get this far, so they can't count as spending or income.
  late final List<Entry> _inView = [
    for (final entry in data.counted)
      if (switch (entry.kind) {
        EntryKind.spent => choice.view != MoneyView.income,
        EntryKind.income => choice.view != MoneyView.spent,
        EntryKind.moved => false,
      })
        entry,
  ];

  /// With a category chosen, each part of a split entry counts in its own category (T13).
  late final List<Entry> _inPeriod = [
    for (final entry in _inView)
      if (!entry.day.isBefore(firstDay) && !entry.day.isAfter(today))
        for (final one in choice.category == null ? [entry] : entry.byShare)
          if (choice.matches(one)) one,
  ];

  /// The entries behind the total, newest first.
  late final List<Entry> entries = () {
    final day = choice.day;
    final shown = [
      for (final (i, entry) in _inPeriod.indexed)
        if (day == null || entry.day == day) (i, entry),
    ];
    // Of two entries on the same day, the one added last comes first.
    shown.sort((a, b) {
      final byDay = b.$2.day.compareTo(a.$2.day);
      return byDay != 0 ? byDay : b.$1.compareTo(a.$1);
    });
    return [for (final (_, entry) in shown) entry];
  }();

  late final int spent = _total(entries, EntryKind.spent);
  late final int income = _total(entries, EntryKind.income);

  /// The large number. In "Both" it is what is left of the income.
  int get total => switch (choice.view) {
    MoneyView.spent => spent,
    MoneyView.income => income,
    MoneyView.both => income - spent,
  };
  String get totalText => isBoth ? showChange(total) : showTaka(total);

  late final List<DayTotal> days = [
    for (var day = firstDay; !day.isAfter(lastDay); day = day.plusDays(1))
      DayTotal(
        day: day,
        spent: _total(_inPeriod.where((e) => e.day == day), EntryKind.spent),
        income: _total(_inPeriod.where((e) => e.day == day), EntryKind.income),
        isLater: day.isAfter(today),
      ),
  ];

  /// What the tiles show, largest first.
  late final List<Group> groups = () {
    final totals = <String, int>{};
    for (final entry in [
      for (final e in entries) ...(choice.category == null ? e.byShare : [e]),
    ]) {
      // In "Both", the income tile would dwarf the rest. What was kept takes its place.
      if (isBoth && entry.kind == EntryKind.income) continue;
      final name = choice.category == null ? groupOf(entry) : entry.shownName;
      totals[name] = (totals[name] ?? 0) + entry.amount;
    }
    final isFiltered = choice.category != null || choice.smallerOnes != null || choice.shop != null;
    if (isBoth && !isFiltered && total > 0) totals[Group.kept] = total;
    return [for (final MapEntry(:key, :value) in totals.entries) Group(name: key, amount: value)]
      ..sort((a, b) => b.amount.compareTo(a.amount));
  }();

  /// "Spent in December", "Food on 5 December"
  String get title => '$_what $_when';

  String get _what {
    final smaller = choice.smallerOnes;
    final name = choice.shop ?? choice.category;
    if (name != null) return name;
    if (smaller != null) return '${smaller.names.length} smaller ones';
    return switch (choice.view) {
      MoneyView.spent => 'Spent',
      MoneyView.income => 'Income',
      MoneyView.both when choice.day != null => 'In and out',
      MoneyView.both => total < 0 ? 'Difference' : 'Kept',
    };
  }

  String get _when {
    final day = choice.day;
    if (day != null) return day == today ? 'today' : 'on ${day.longName}';
    return switch (choice.period) {
      Period.month => 'in ${today.monthName}',
      Period.sevenDays => 'in the last 7 days',
      Period.thirtyDays => 'in the last 30 days',
    };
  }

  /// "৳1,850 less than Nov", comparing with the same days of last month.
  String get comparison {
    if (choice.view != MoneyView.spent || choice.period != Period.month) return 'All months';
    final start = firstDay.plusDays(-1).firstOfMonth;
    // Last month may be shorter: on 31 March, compare with all of February.
    final sameDay = start.plusDays(today.day - 1);
    final end = sameDay.isAfter(start.lastOfMonth) ? start.lastOfMonth : sameDay;
    final before = _total(_inView.where((e) => !e.day.isBefore(start) && !e.day.isAfter(end)), EntryKind.spent);
    if (before == 0) return 'All months';
    final difference = before - spent;
    return '৳${digits(difference)} ${difference >= 0 ? 'less' : 'more'} than ${start.shortMonth}';
  }

  /// Shown in place of the tiles when there is nothing to show.
  String get emptyText {
    if (_inView.isEmpty) return 'Your days and categories show here after your first entry.';
    final isIncome = choice.view == MoneyView.income;
    if (choice.day != null) return isIncome ? 'Nothing came in on this day.' : 'You spent nothing on this day.';
    return isIncome ? 'No income $_when.' : 'Nothing spent $_when.';
  }
}

int _total(Iterable<Entry> entries, EntryKind kind) =>
    entries.where((e) => e.kind == kind).fold(0, (sum, e) => sum + e.amount);
