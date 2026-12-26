import 'package:flutter/widgets.dart';

import '../entries/entry_page.dart';
import '../look/look.dart';
import '../money/days.dart';
import '../money/entry.dart';
import '../money/taka.dart';
import 'open_page.dart';
import 'small_parts.dart';

/// One entry in any list. Tapping it opens the entry.
class EntryRow extends StatelessWidget {
  const EntryRow(this.entry, {super.key, this.today, this.detail, this.hasLine = true});

  final Entry entry;

  /// Needed when there is no [detail], to say "today".
  final DateTime? today;

  /// The category and the day when left out.
  final String? detail;
  final bool hasLine;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return ListRow(
      icon: iconForEntry(entry),
      name: entry.name,
      detail: detail ?? '${entry.category}, ${entry.day == today ? 'today' : entry.day.shortName}',
      amount: '${entry.kind == EntryKind.income ? '+' : ''}${showTaka(entry.amount)}',
      amountColor: switch (entry.kind) {
        EntryKind.spent => look.ink,
        EntryKind.income => look.incomeText,
        EntryKind.moved => look.quietInk,
      },
      hasLine: hasLine,
      onTap: () => openPage(context, EntryPage(entry.id)),
    );
  }
}
