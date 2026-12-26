import 'package:flutter/widgets.dart';

import '../look/look.dart';
import '../look/words.dart';
import '../money/days.dart';
import '../money/entry.dart';
import '../money/taka.dart';
import '../shared/small_parts.dart';
import 'activity_days.dart';

/// One day: its name, what it adds up to, and its entries.
class DayCard extends StatelessWidget {
  const DayCard({super.key, required this.day, required this.today, required this.choice, required this.onOpen});

  final ActivityDay day;
  final DateTime today;
  final ActivityChoice choice;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return ListCard(
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 6),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Semantics(header: true, child: Words(_title, size: WordSize.heading, heavy: true)),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (day.income > 0) Badge('${showTaka(day.income)} in', look.income[1]),
                  if (day.spent > 0) Badge('${showTaka(day.spent)} spent', look.spending[_shade]),
                  // Moved money isn't spent or earned, so it is only added up when the person asks for it.
                  if (choice.kind == EntryKind.moved) Badge('${showTaka(day.moved)} moved', Fill(look.tint, look.ink)),
                ],
              ),
            ],
          ),
        ),
        for (final entry in day.entries)
          ListRow(
            icon: iconForEntry(entry),
            name: entry.name,
            detail: _detail(entry),
            amount: '${entry.kind == EntryKind.income ? '+' : ''}${showTaka(entry.amount)}',
            amountColor: switch (entry.kind) {
              EntryKind.spent => look.ink,
              EntryKind.income => look.incomeText,
              EntryKind.moved => look.quietInk,
            },
            hasLine: true,
            onTap: () => onOpen(entry.name),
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

  String _detail(Entry entry) {
    final what = switch (entry.kind) {
      EntryKind.spent => entry.category,
      EntryKind.income => 'Income',
      EntryKind.moved => 'Moved, not spent',
    };
    // While searching, the account explains why an entry was found.
    return choice.isSearching && entry.kind != EntryKind.moved ? '$what, ${entry.account}' : what;
  }
}
