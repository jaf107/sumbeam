import '../look/icons.dart';

enum ComingKind { bill, investing, income }

/// Money expected to go out or come in.
class ComingUp {
  const ComingUp({required this.name, required this.kind, required this.day, required this.amount, required this.icon});

  final String name;
  final ComingKind kind;
  final DateTime day;
  final int amount;
  final AppIcon icon;
}

/// The three that Home has room for: the next ones, and always the next income if there is any.
List<ComingUp> nextThree(List<ComingUp> all) {
  final sorted = [...all]..sort(_soonestFirst);
  if (sorted.length <= 3) return sorted;
  final next = sorted.take(3).toList();
  final income = sorted.where((c) => c.kind == ComingKind.income).firstOrNull;
  if (income != null && !next.contains(income)) next.last = income;
  return next;
}

/// On the same day, money going out comes before money coming in.
int _soonestFirst(ComingUp a, ComingUp b) {
  final byDay = a.day.compareTo(b.day);
  return byDay != 0 ? byDay : a.kind.index.compareTo(b.kind.index);
}

/// How much the bills before the next income come to above what the person has. Zero when there is enough.
int shortBeforeIncome(List<ComingUp> all, int have) {
  final income = all.where((c) => c.kind == ComingKind.income).map((c) => c.day).toList()..sort();
  if (income.isEmpty) return 0;
  final due = all
      .where((c) => c.kind != ComingKind.income && !c.day.isAfter(income.first))
      .fold(0, (sum, c) => sum + c.amount);
  return due > have ? due - have : 0;
}
