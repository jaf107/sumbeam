import 'package:flutter/widgets.dart';

import '../coming_up/coming_up_page.dart';
import '../coming_up/open_coming.dart';
import '../coming_up/salary_day_page.dart';
import '../halal/give_away_page.dart';
import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/coming_up.dart';
import '../money/days.dart';
import '../money/entry.dart';
import '../money/found_monthly.dart';
import '../money/halal.dart';
import '../money/my_money.dart';
import '../money/taka.dart';
import '../shared/entry_row.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';
import '../shared/tap_area.dart';
import 'home_choice.dart';
import 'home_numbers.dart';

/// The next bills and the next income.
class ComingUpCard extends StatelessWidget {
  const ComingUpCard({super.key, required this.data, this.rows = 3});

  final MyMoney data;

  /// How many it has room for.
  final int rows;

  /// Until the person says when their salary comes, or that it isn't fixed.
  static bool asksSalary(MyMoney data) => data.salary == null && !data.settings.hasSaidSalary;

  /// Someone new, with no entries yet, isn't asked anything here.
  static bool hasAnything(MyMoney data) =>
      data.leftToGive > 0 || data.comingUp.isNotEmpty || (asksSalary(data) && data.entries.isNotEmpty);

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final comingUp = data.comingUp;
    final toGive = data.leftToGive;
    // Interest to give away takes one row, so the card stays as long as it is.
    final next = nextFew(comingUp, toGive > 0 ? rows - 1 : rows);
    final short = shortBeforeIncome(comingUp, data.have);
    return ListCard(
      children: [
        TapArea(
          onTap: () => openPage(context, const ComingUpPage()),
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
                Expanded(child: Paragraph('Bills before your salary come to ৳${digits(short)} more than you have.')),
              ],
            ),
          ),
        if (toGive > 0)
          ListRow(
            icon: AppIcon.gift,
            name: 'Interest to give away',
            detail: 'Whenever you choose',
            amount: showTaka(toGive),
            hasLine: false,
            onTap: () => openPage(context, const GiveAwayPage()),
          ),
        for (final (i, coming) in next.indexed)
          ComingRow(coming, detail: coming.late ?? coming.day.longName, hasLine: i > 0 || toGive > 0),
        if (asksSalary(data))
          ListRow(
            icon: AppIcon.calendar,
            name: 'Add your salary day and bills',
            detail: data.foundSalary == null ? 'So Home can warn you in time' : 'Sumbeam found some to confirm',
            hasLine: comingUp.isNotEmpty || toGive > 0,
            hasArrow: true,
            onTap: () => openPage(context, const SalaryDayPage(isFirstTime: true)),
          ),
      ],
    );
  }
}

/// The newest entries behind the number above.
class LatestCard extends StatelessWidget {
  const LatestCard({super.key, required this.numbers, this.rows = 3, required this.onSeeAll});

  final HomeNumbers numbers;

  /// How many it has room for.
  final int rows;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final entries = numbers.entries;
    final count = entries.length;
    final title = switch (count) {
      0 => 'No entries',
      _ when numbers.choice.filters.isEmpty => 'Latest',
      1 => '1 entry',
      _ => '$count entries',
    };
    // Any entry would do: it is only measured.
    final measured =
        entries.firstOrNull ??
        Entry(id: '', kind: EntryKind.spent, day: numbers.today, name: 'Entry', category: '', amount: 0, account: '');
    return ConstrainedBox(
      // As high as with three entries and the button, so the page doesn't jump while days are picked.
      constraints: const BoxConstraints(minHeight: 250),
      child: ListCard(
        children: [
          Semantics(header: true, child: Words(title, size: WordSize.heading, heavy: true)),
          const SizedBox(height: 2),
          for (final (i, entry) in entries.take(rows).indexed) EntryRow(entry, today: numbers.today, hasLine: i > 0),
          // Room for the rest, unseen, so the card below doesn't move when a day with fewer entries is picked.
          for (var i = count; i < rows; i++) _unseen(EntryRow(measured, today: numbers.today, hasLine: true)),
          _unseen(
            visible: count > rows,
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
          ),
        ],
      ),
    );
  }
}

/// Only shown when something stops entries from arriving, or while the setup isn't finished.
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

/// Takes its room but isn't seen, heard or tapped.
Widget _unseen(Widget child, {bool visible = false}) =>
    Visibility(visible: visible, maintainSize: true, maintainAnimation: true, maintainState: true, child: child);
