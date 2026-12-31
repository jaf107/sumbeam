import '../home/home_choice.dart';
import '../money/days.dart';
import '../money/entry.dart';
import '../money/halal.dart';
import '../money/my_money.dart';
import '../money/taka.dart';

/// What the person asked Activity to show.
class ActivityChoice {
  const ActivityChoice({this.kind, this.search = ''});

  /// Opens with the same entries as the Home card that led here, as closely as a search can.
  factory ActivityChoice.fromHome(HomeChoice home) => ActivityChoice(
    kind: switch (home.view) {
      MoneyView.spent => EntryKind.spent,
      MoneyView.income => EntryKind.income,
      MoneyView.both => null,
    },
    search: home.shop ?? home.category ?? home.day?.longName ?? '',
  );

  /// Null shows every kind.
  final EntryKind? kind;
  final String search;

  bool get isSearching => search.trim().isNotEmpty;

  bool matches(Entry entry) => (kind == null || entry.kind == kind) && _hasWords(entry);

  /// Looks in everything a person may remember: the shop, the category, the account, the amount or the day.
  bool _hasWords(Entry entry) {
    final words = search.trim().toLowerCase();
    final amount = digits(entry.amount);
    final texts = [
      entry.name,
      entry.categories,
      entry.account,
      ?entry.toAccount,
      ...entry.labels,
      ?entry.loanNote,
      amount,
      amount.replaceAll(',', ''),
      // Also as banks write it, for an amount copied from a message.
      foreignDigits(entry.amount),
    ];
    return texts.any((text) => text.toLowerCase().contains(words)) ||
        // From its start, or "5 December" would also find the 15th and the 25th.
        entry.day.longName.toLowerCase().startsWith(words);
  }
}

/// One day's card: its entries and what they add up to.
class ActivityDay {
  ActivityDay(this.day, this.entries, {required this.income, required this.shareOfTopDay});

  final DateTime day;

  /// Newest first.
  final List<Entry> entries;

  /// Without interest that is kept apart, or loans.
  final int income;

  /// This day's spending next to the month's most expensive day, from 0 to 1. Decides how strong the badge is.
  final double shareOfTopDay;

  late final int spent = _sum(EntryKind.spent);
  late final int moved = _sum(EntryKind.moved);

  /// Loans are never spending.
  int _sum(EntryKind kind) =>
      entries.where((e) => e.kind == kind && e.loan == null).fold(0, (sum, e) => sum + e.amount);
}

/// Groups the entries that match into days, newest day first.
List<ActivityDay> daysFor(MyMoney money, ActivityChoice choice) {
  final entries = money.entries;
  // Counted over all entries, so a day keeps its shade while the person searches.
  final spentOn = <DateTime, int>{};
  for (final entry in entries.where((e) => e.kind == EntryKind.spent && e.loan == null)) {
    spentOn[entry.day] = (spentOn[entry.day] ?? 0) + entry.amount;
  }
  final topOfMonth = <DateTime, int>{};
  spentOn.forEach((day, amount) {
    final month = day.firstOfMonth;
    if (amount > (topOfMonth[month] ?? 0)) topOfMonth[month] = amount;
  });

  final byDay = <DateTime, List<Entry>>{};
  for (final entry in latestFirst(entries.where(choice.matches))) {
    byDay.putIfAbsent(entry.day, () => []).add(entry);
  }
  return [
    for (final day in byDay.keys)
      ActivityDay(
        day,
        byDay[day]!,
        income: _incomeIn(byDay[day]!, money),
        shareOfTopDay: (spentOn[day] ?? 0) / (topOfMonth[day.firstOfMonth] ?? 1),
      ),
  ];
}

int _incomeIn(List<Entry> entries, MyMoney money) => entries
    .where((e) => e.kind == EntryKind.income && e.loan == null && !money.isKeptApart(e))
    .fold(0, (sum, e) => sum + e.amount);
