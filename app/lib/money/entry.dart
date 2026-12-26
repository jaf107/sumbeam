import '../look/icons.dart';

/// What an entry did to the person's money.
enum EntryKind {
  spent,
  income,

  /// Money moved between the person's own accounts, a card bill payment included. Never counts as spending or income.
  moved,
}

/// One real payment, however many messages told us about it.
class Entry {
  const Entry({
    required this.id,
    required this.kind,
    required this.day,
    required this.name,
    required this.category,
    required this.amount,
    required this.account,
    this.toAccount,
  });

  final String id;
  final EntryKind kind;
  final DateTime day;

  /// The shop, the person or the bank.
  final String name;

  /// "Food", "Transport". Income is grouped by its name instead.
  final String category;

  /// In poisha, always above zero.
  final int amount;

  /// Where the money came from or, for income, where it arrived.
  final String account;

  /// Only for money moved between the person's own accounts.
  final String? toAccount;
}

/// Newest day first. Within a day, the entry added last comes first.
List<Entry> latestFirst(Iterable<Entry> entries) {
  final byDay = <DateTime, List<Entry>>{};
  for (final entry in entries.toList().reversed) {
    byDay.putIfAbsent(entry.day, () => []).add(entry);
  }
  final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
  return [for (final day in days) ...byDay[day]!];
}

AppIcon iconForEntry(Entry entry) => switch (entry.kind) {
  EntryKind.spent => iconForCategory(entry.category),
  EntryKind.income => AppIcon.plus,
  EntryKind.moved => AppIcon.swap,
};

AppIcon iconForCategory(String category) => switch (category) {
  'Food' => AppIcon.food,
  'Shopping' => AppIcon.shopping,
  'Bills' => AppIcon.bill,
  'Transport' => AppIcon.car,
  'Health' => AppIcon.heart,
  'Household' => AppIcon.home,
  'Fun' => AppIcon.ticket,
  'Gifts' => AppIcon.gift,
  'Family' => AppIcon.people,
  'Learning' => AppIcon.book,
  'Not sorted' => AppIcon.help,
  _ => AppIcon.tag,
};
