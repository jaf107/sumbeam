import 'package:flutter/widgets.dart';

import '../money/days.dart';
import '../money/entry.dart';
import '../money/money_store.dart';
import '../money/my_money.dart';
import '../money/taka.dart';
import '../shared/detail_page.dart';
import '../shared/entry_row.dart';
import '../shared/small_parts.dart';
import '../shared/split_page.dart';

/// Everything with one label, such as a trip: what it cost, its days and its entries.
class LabelPage extends StatelessWidget implements AboutOne {
  const LabelPage(this.label, {super.key});

  final String label;

  @override
  Object get one => label;

  @override
  Widget build(BuildContext context) {
    final money = MoneyScope.of(context).now;
    final entries = money.withLabel(label);
    if (entries.isEmpty) {
      return DetailPage(
        title: label,
        children: const [
          ListCard(children: [CardHeading('No payments with this label')]),
        ],
      );
    }
    return DetailPage(
      title: label,
      amount: '${entries.any((e) => e.isRough) ? '~' : ''}${showTaka(money.labelTotal(label))}',
      subtitle: _dates(entries.last.day, entries.first.day),
      children: [
        ListCard(
          children: [
            CardHeading('${entries.length} ${entries.length == 1 ? 'payment' : 'payments'}'),
            for (final (i, entry) in entries.indexed)
              EntryRow(
                entry,
                detail: [entry.day.shortName, ?entry.foreign?.text, ?entry.loanNote].join(', '),
                hasLine: i > 0,
              ),
          ],
        ),
      ],
    );
  }

  /// "2 to 9 Dec", "28 Nov to 9 Dec", or with the years when they differ.
  static String _dates(DateTime from, DateTime to) {
    if (from == to) return from.shortName;
    if (from.year != to.year) return '${from.shortName} ${from.year} to ${to.shortName} ${to.year}';
    if (from.month == to.month) return '${from.day} to ${to.shortName}';
    return '${from.shortName} to ${to.shortName}';
  }
}

extension Labels on MyMoney {
  /// The entries with [label], the latest first.
  List<Entry> withLabel(String label) => latestFirst(entries.where((e) => e.labels.contains(label)));

  /// Spent with [label], less what came back, such as a refund with the same label. Loans and work costs the office
  /// pays back don't count, nor does their return, as in every other total (T6, T12).
  int labelTotal(String label) => withLabel(label)
      .where((e) => e.loan == null)
      .fold(
        0,
        (sum, e) => switch (e.kind) {
          EntryKind.spent => sum + e.amount,
          EntryKind.income => sum - e.amount,
          EntryKind.moved => sum,
        },
      );

  /// Every label on an entry, in the order first met.
  Set<String> get usedLabels => {for (final e in entries) ...e.labels};
}
