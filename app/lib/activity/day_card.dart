import 'package:flutter/widgets.dart';

import '../look/look.dart';
import '../money/days.dart';
import '../money/entry.dart';
import '../money/halal.dart';
import '../money/money_store.dart';
import '../money/my_money.dart';
import '../money/taka.dart';
import '../shared/entry_row.dart';
import '../shared/small_parts.dart';
import 'activity_days.dart';

/// One day: its name, what it adds up to, and its entries.
class DayCard extends StatelessWidget {
  const DayCard({super.key, required this.day, required this.today, required this.choice, this.picked, this.onTick});

  final ActivityDay day;
  final DateTime today;
  final ActivityChoice choice;

  /// The ticked entries while several are picked, and null otherwise.
  final Set<String>? picked;
  final ValueChanged<Entry>? onTick;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final money = MoneyScope.of(context).now;
    return ListCard(
      children: [
        CardHeading(
          _title,
          badges: [
            if (day.income > 0) Badge('${showTaka(day.income)} in', look.income[1]),
            if (day.spent > 0) Badge('${showTaka(day.spent)} spent', look.spending[_shade]),
            // Moved money isn't spent or earned, so it is only added up when the person asks for it.
            if (choice.kind == EntryKind.moved) Badge('${showTaka(day.moved)} moved', Fill(look.tint, look.ink)),
          ],
        ),
        for (final entry in day.entries)
          EntryRow(
            entry,
            detail: _detail(entry, money),
            isTicked: picked?.contains(entry.id),
            onTick: picked == null ? null : () => onTick!(entry),
          ),
      ],
    );
  }

  String get _title {
    if (day.day == today) return 'Today';
    final year = day.day.year == today.year ? '' : ' ${day.day.year}';
    return '${day.day.weekdayName}, ${day.day.shortName}$year';
  }

  /// The strongest shade is for the most expensive day of its month.
  int get _shade => day.shareOfTopDay >= 1
      ? 0
      : day.shareOfTopDay >= 0.34
      ? 1
      : 4;

  String _detail(Entry entry, MyMoney money) {
    final what =
        money.interestNote(entry) ??
        switch (entry.kind) {
          EntryKind.spent => entry.category,
          EntryKind.income => 'Income',
          EntryKind.moved => 'Moved, not spent',
        };
    // While searching, the account explains why an entry was found.
    return choice.isSearching && entry.kind != EntryKind.moved ? '$what, ${entry.account}' : what;
  }
}
