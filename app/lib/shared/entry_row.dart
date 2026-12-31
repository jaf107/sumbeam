import 'package:flutter/widgets.dart';

import '../entries/entry_page.dart';
import '../look/look.dart';
import '../money/days.dart';
import '../money/entry.dart';
import '../money/halal.dart';
import '../money/money_store.dart';
import '../money/taka.dart';
import 'open_page.dart';
import 'small_parts.dart';
import 'split_page.dart';
import 'tick_box.dart';

/// One entry in any list. Tapping it opens the entry, or ticks it while several are picked.
class EntryRow extends StatelessWidget {
  const EntryRow(this.entry, {super.key, this.today, this.detail, this.hasLine = true, this.isTicked, this.onTick});

  final Entry entry;

  /// Needed when there is no [detail], to say "today".
  final DateTime? today;

  /// The category and the day when left out.
  final String? detail;
  final bool hasLine;

  /// Null unless several are being picked.
  final bool? isTicked;
  final VoidCallback? onTick;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final money = MoneyScope.of(context).now;
    return ListRow(
      icon: money.iconFor(entry),
      picture: isTicked == null ? null : TickBox(isTicked!),
      name: entry.shownName,
      detail:
          detail ??
          '${money.kindNote(entry) ?? _what(entry)}, ${entry.day == today ? 'today' : entry.day.shortName}'
              '${entry.foreign == null ? '' : ', ${entry.foreign!.text}'}',
      amount: '${entry.kind == EntryKind.income ? '+' : ''}${entry.amountText}',
      amountColor: switch (entry.kind) {
        EntryKind.spent => look.ink,
        // Interest to give away isn't the person's income, so it isn't green.
        EntryKind.income => money.isKeptApart(entry) ? look.quietInk : look.incomeText,
        EntryKind.moved => look.quietInk,
      },
      hasLine: hasLine,
      isOpen: Beside.isOpen(context, EntryPage(entry.id)),
      onTap: onTick ?? () => openPage(context, EntryPage(entry.id)),
    );
  }

  /// "Family, Travel" for a split entry, and "৳3,000 of ৳12,000" for one of its parts in a list of one category.
  static String _what(Entry entry) => switch (entry.wholeOfSplit) {
    final whole? => '${showTaka(entry.amount)} of ${showTaka(whole)}',
    null => entry.categories,
  };
}
