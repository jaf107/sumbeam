import 'entry.dart';
import 'monthly_bill.dart';
import 'my_money.dart';

/// Payments that look like they come every month. The person is always asked before one is added.
extension FoundMonthly on MyMoney {
  /// Seen once in each of the last three months, around the same day and for about the same amount.
  List<FoundBill> get foundBills => [
    for (final group in _byName(EntryKind.spent))
      if (group.length == 3 && _isMonthly(group) && !_isKnown(group.first.name)) FoundBill(group),
  ];

  /// In any case, because an answer saved earlier may have the name in the message's capitals.
  bool _isKnown(String name) =>
      [...bills.map((b) => b.name), ...settings.notMonthly].any((n) => n.toUpperCase() == name.toUpperCase());

  /// The largest income that came in two months in a row. Null when there is none.
  List<Entry>? get foundSalary {
    final groups = [
      for (final group in _byName(EntryKind.income))
        if (group.length >= 2 && _isMonthly(group.take(2).toList())) group.take(2).toList(),
    ]..sort((a, b) => b.first.amount.compareTo(a.first.amount));
    return groups.firstOrNull;
  }

  /// Newest first, and only the last three months.
  List<List<Entry>> _byName(EntryKind kind) {
    final from = DateTime.utc(today.year, today.month - 2);
    final groups = <String, List<Entry>>{};
    // Interest comes every month too, but it is no salary and no bill.
    for (final entry in latestFirst(entries.where((e) => e.kind == kind && e.interest == null))) {
      if (!entry.day.isBefore(from)) groups.putIfAbsent(entry.name, () => []).add(entry);
    }
    return [...groups.values];
  }

  /// This month's may not be here yet, so the newest may be from this month or the last.
  bool _isMonthly(List<Entry> group) {
    for (var i = 1; i < group.length; i++) {
      final (newer, older) = (group[i - 1], group[i]);
      final days = newer.day.difference(older.day).inDays;
      final isFar = (newer.amount - older.amount).abs() * 3 > older.amount;
      if (days < 25 || days > 36 || isFar) return false;
    }
    return today.difference(group.first.day).inDays <= 36;
  }
}

class FoundBill {
  const FoundBill(this.payments);

  /// Newest first.
  final List<Entry> payments;

  String get name => payments.first.name;
  int get amount => payments.first.amount;
  int get date => payments.first.day.day;

  MonthlyBill get bill => MonthlyBill(
    name: name,
    amount: amount,
    date: date,
    icon: iconForCategory(payments.first.category),
    doneUntil: payments.first.day,
  );
}
