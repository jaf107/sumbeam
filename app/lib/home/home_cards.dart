import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/coming_up.dart';
import '../money/days.dart';
import '../money/entry.dart';
import '../money/taka.dart';
import '../shared/small_parts.dart';
import '../shared/tap_area.dart';
import 'home_choice.dart';
import 'home_data.dart';
import 'home_numbers.dart';
import 'places.dart';

/// The next bills and the next income.
class ComingUpCard extends StatelessWidget {
  const ComingUpCard({super.key, required this.data, required this.onOpen});

  final HomeData data;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final short = shortBeforeIncome(data.comingUp, totalHave(data.accounts));
    return ListCard(
      children: [
        TapArea(
          onTap: () => onOpen('Coming up'),
          label: 'Coming up. See all',
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Row(
              children: [
                const Expanded(child: Words('Coming up', size: WordSize.heading, heavy: true)),
                LineIcon(AppIcon.right, size: 18, color: look.ink, thickness: 2),
              ],
            ),
          ),
        ),
        if (short > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              spacing: 8,
              children: [
                const AlertDot(),
                Expanded(
                  child: Text(
                    'Bills before your salary come to ৳${digits(short)} more than you have.',
                    style: wordsStyle(context, WordSize.body),
                  ),
                ),
              ],
            ),
          ),
        for (final (i, coming) in nextThree(data.comingUp).indexed)
          ListRow(
            icon: coming.icon,
            name: coming.name,
            detail: coming.day.longName,
            amount: showChange(coming.kind == ComingKind.income ? coming.amount : -coming.amount),
            amountColor: switch (coming.kind) {
              ComingKind.income => look.incomeText,
              ComingKind.bill => look.spendingText,
              // Money put aside is still the person's own, so it isn't red.
              ComingKind.investing => look.ink,
            },
            hasLine: i > 0,
            onTap: () => onOpen(coming.name),
          ),
      ],
    );
  }
}

/// The newest entries behind the number above.
class LatestCard extends StatelessWidget {
  const LatestCard({super.key, required this.numbers, required this.onOpen, required this.onSeeAll});

  final HomeNumbers numbers;
  final ValueChanged<String> onOpen;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final entries = numbers.entries;
    final count = entries.length;
    final title = numbers.choice.filters.isEmpty ? 'Latest' : (count == 1 ? '1 entry' : '$count entries');
    return ConstrainedBox(
      // Keeps the page from jumping while days are picked.
      constraints: const BoxConstraints(minHeight: 236),
      child: ListCard(
        children: [
          Semantics(header: true, child: Words(title, size: WordSize.heading, heavy: true)),
          const SizedBox(height: 2),
          for (final (i, entry) in entries.take(3).indexed)
            ListRow(
              icon: entry.kind == EntryKind.income ? AppIcon.plus : iconForCategory(entry.category),
              name: entry.name,
              detail: '${entry.category}, ${entry.day == numbers.today ? 'today' : entry.day.shortName}',
              amount: '${entry.kind == EntryKind.income ? '+' : ''}${showTaka(entry.amount)}',
              amountColor: entry.kind == EntryKind.income ? look.incomeText : null,
              hasLine: i > 0,
              onTap: () => onOpen(entry.name),
            ),
          if (count > 3)
            TapArea(
              onTap: onSeeAll,
              label: 'See all $count in Activity',
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: look.line)),
                ),
                child: Row(
                  children: [
                    Expanded(child: Words('See all $count in Activity', heavy: true)),
                    LineIcon(AppIcon.right, size: 18, color: look.ink, thickness: 2),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Only shown when something stops entries from arriving.
class ProblemStrip extends StatelessWidget {
  const ProblemStrip({super.key, required this.problem, required this.onTap});

  final String problem;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return TapArea(
      onTap: onTap,
      label: problem,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
        decoration: look.box(look.tint),
        child: Row(
          spacing: 12,
          children: [
            const AlertDot(size: 10),
            Expanded(child: Words(problem, heavy: true)),
            LineIcon(AppIcon.right, size: 18, color: look.ink, thickness: 2),
          ],
        ),
      ),
    );
  }
}

/// What each period is called on the sheet that asks "Which days?"
String periodName(Period period) => switch (period) {
  Period.month => 'This month',
  Period.sevenDays => 'Last 7 days',
  Period.thirtyDays => 'Last 30 days',
};
