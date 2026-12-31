import '../money/days.dart';
import '../money/entry.dart';
import '../money/halal.dart';
import '../money/my_money.dart';
import '../money/taka.dart';

/// Income, spending and what was kept in one month.
class MonthTotal {
  const MonthTotal(this.month, {required this.income, required this.spent});

  /// Its first day.
  final DateTime month;
  final int income;
  final int spent;

  /// Below zero when more was spent than came in.
  int get kept => income - spent;
}

/// One category, now and in the month before.
class CategoryChange {
  const CategoryChange(this.category, {required this.now, required this.before});

  final String category;
  final int now;
  final int before;

  int get difference => now - before;

  String get detail {
    if (now == 0) return 'Nothing now, was ${showTaka(before)}';
    if (before == 0) return '${showTaka(now)} now, nothing then';
    return '${showTaka(now)} now, was ${showTaka(before)}';
  }
}

/// Works out everything the page about months shows. It draws nothing.
class MonthNumbers {
  MonthNumbers(this.money, {DateTime? month}) : month = (month ?? money.today).firstOfMonth;

  /// A phone has room for this many side by side.
  static const mostMonths = 6;

  final MyMoney money;
  final DateTime month;

  bool get isNow => month == money.today.firstOfMonth;

  /// Oldest first, this month last. Starts at the first month with entries.
  late final List<MonthTotal> months = [
    for (var back = mostMonths - 1; back >= 0; back--)
      if (_monthsAgo(back) case final month when !month.isBefore(_firstDay.firstOfMonth))
        MonthTotal(month, income: _sum(EntryKind.income, month), spent: _sum(EntryKind.spent, month)),
  ];

  late final MonthTotal total = months.firstWhere((m) => m.month == month);

  /// The month before, when there is one. A month that Sumbeam only saw the end of would compare badly.
  late final MonthTotal? before = () {
    final i = months.indexWhere((m) => m.month == month);
    if (i < 1) return null;
    final isWhole = months[i - 1].month != _firstDay.firstOfMonth || _firstDay.day <= 7;
    return isWhole ? months[i - 1] : null;
  }();

  /// How far to count: today, or the end of an older month.
  late final int lastDate = isNow ? money.today.day : month.lastOfMonth.day;

  /// Spending up to each day, so the last one is the total. The first is day 1.
  late final List<int> running = _running(month, lastDate);
  late final List<int>? runningBefore = switch (before) {
    final before? => _running(before.month, before.month.lastOfMonth.day),
    null => null,
  };

  /// This month is compared with the same days of the month before. An older month with the whole one.
  late final int _datesBefore = isNow && lastDate < month.lastOfMonth.day ? lastDate : 31;

  /// Largest change first.
  late final List<CategoryChange> changes = () {
    final before = this.before;
    if (before == null) return <CategoryChange>[];
    final (now, then) = (_byCategory(month, 31), _byCategory(before.month, _datesBefore));
    return [
      for (final category in {...now.keys, ...then.keys})
        CategoryChange(category, now: now[category] ?? 0, before: then[category] ?? 0),
    ]..sort((a, b) {
      final byChange = b.difference.abs().compareTo(a.difference.abs());
      return byChange != 0 ? byChange : b.now.compareTo(a.now);
    });
  }();

  /// Largest first.
  late final List<(String, int)> categories = [
    for (final MapEntry(key: name, value: amount) in _byCategory(month, 31).entries) (name, amount),
  ]..sort((a, b) => b.$2.compareTo(a.$2));

  late final int difference = changes.fold(0, (sum, c) => sum + c.difference);

  String get title {
    final before = this.before;
    final start = isNow ? 'You’ve spent' : 'You spent';
    if (before == null) return '$start ${showTaka(total.spent)} ${isNow ? 'so far' : 'in ${month.monthName}'}';
    final than = _datesBefore == 31 ? 'in ${before.month.monthName}' : 'by ${dayBefore(before.month).longName}';
    return difference == 0 ? '$start the same as $than' : '$start ${moreOrLess(difference)} than $than';
  }

  DateTime dayBefore(DateTime month) =>
      lastDate > month.lastOfMonth.day ? month.lastOfMonth : DateTime.utc(month.year, month.month, lastDate);

  String get subtitle {
    if (before == null) {
      return months.length == 1
          ? 'From next month, Sumbeam shows what changed.'
          : month == months.first.month
          ? 'The earliest month you have.'
          : 'Sumbeam saw only the end of the month before.';
    }
    final main = changes.where((c) => c.difference * difference > 0).firstOrNull;
    return main == null ? '' : 'Mostly ${main.category}, ${moreOrLess(main.difference)}.';
  }

  /// What is kept in a usual month. This month isn't over, so it doesn't count.
  late final int? usuallyKept = () {
    final over = [...months.where((m) => m.month != money.today.firstOfMonth)];
    if (over.isEmpty) return null;
    final average = over.fold(0, (sum, m) => sum + m.kept) / over.length;
    return (average / taka(1000)).round() * taka(1000);
  }();

  late final List<Entry> biggest = [..._entriesOf(EntryKind.spent, month)]
    ..sort((a, b) => b.amount.compareTo(a.amount));

  /// Interest that came in this month and isn't income.
  late final int keptApart = money.keptApart
      .where((e) => e.day.firstOfMonth == month)
      .fold(0, (sum, e) => sum + e.amount);

  late final DateTime _firstDay = money.entries.fold(money.today, (first, e) => e.day.isBefore(first) ? e.day : first);

  DateTime _monthsAgo(int months) => DateTime.utc(money.today.year, money.today.month - months);

  Iterable<Entry> _entriesOf(EntryKind kind, DateTime month) =>
      money.counted.where((e) => e.kind == kind && e.day.firstOfMonth == month);

  int _sum(EntryKind kind, DateTime month) => _entriesOf(kind, month).fold(0, (sum, e) => sum + e.amount);

  Map<String, int> _byCategory(DateTime month, int lastDate) {
    final sums = <String, int>{};
    for (final entry in _entriesOf(EntryKind.spent, month)) {
      if (entry.day.day > lastDate) continue;
      for (final (category, share) in entry.shares) {
        sums[category] = (sums[category] ?? 0) + share;
      }
    }
    return sums;
  }

  List<int> _running(DateTime month, int lastDate) {
    final onDate = List.filled(lastDate, 0);
    for (final entry in _entriesOf(EntryKind.spent, month)) {
      if (entry.day.day <= lastDate) onDate[entry.day.day - 1] += entry.amount;
    }
    var sum = 0;
    return [for (final amount in onDate) sum += amount];
  }
}

String moreOrLess(int difference) => '${showTaka(difference.abs())} ${difference > 0 ? 'more' : 'less'}';
