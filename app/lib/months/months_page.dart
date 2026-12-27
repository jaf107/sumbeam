import 'package:flutter/widgets.dart';

import '../activity/activity_days.dart';
import '../halal/give_away_page.dart';
import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/days.dart';
import '../money/entry.dart';
import '../money/halal.dart';
import '../money/money_store.dart';
import '../money/taka.dart';
import '../shared/bottom_bar.dart';
import '../shared/detail_page.dart';
import '../shared/entry_row.dart';
import '../shared/open_page.dart';
import '../shared/room.dart';
import '../shared/segments.dart';
import '../shared/share_bar.dart';
import '../shared/small_parts.dart';
import 'kept_bars.dart';
import 'month_numbers.dart';
import 'running_chart.dart';

/// Looks back: how a month went, and what changed from the one before.
class MonthsPage extends StatefulWidget {
  const MonthsPage({super.key});

  @override
  State<MonthsPage> createState() => _MonthsPageState();
}

class _MonthsPageState extends State<MonthsPage> {
  /// Null is this month.
  DateTime? _month;

  void _choose(DateTime month) => setState(() => _month = month);

  @override
  Widget build(BuildContext context) {
    final numbers = MonthNumbers(MoneyScope.of(context).now, month: _month);
    final cards = _cards(numbers);
    return DetailPage(
      width: 1120,
      title: numbers.title,
      titleMayWrap: true,
      subtitle: numbers.subtitle.isEmpty ? null : numbers.subtitle,
      children: [
        if (numbers.months.length > 1)
          Segments(
            options: [for (final m in numbers.months) Segment(m.month, m.month.shortMonth)],
            current: numbers.month,
            onChoose: _choose,
          ),
        if (Room.of(context).isWide)
          LayoutBuilder(
            builder: (context, space) => space.maxWidth < 640
                ? _column([for (final (_, card) in cards) card])
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 20,
                    children: [
                      for (final isLeft in [true, false])
                        Expanded(
                          child: _column([
                            for (final (goesLeft, card) in cards)
                              if (goesLeft == isLeft) card,
                          ]),
                        ),
                    ],
                  ),
          )
        else
          for (final (_, card) in cards) card,
      ],
    );
  }

  Widget _column(List<Widget> cards) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 20, children: cards);

  /// From top to bottom, and whether each goes on the left when there are two columns.
  List<(bool, Widget)> _cards(MonthNumbers numbers) => [
    (true, ListCard(children: [const CardHeading('Day by day'), RunningChart(numbers)])),
    if (numbers.before != null)
      (false, _changed(numbers))
    else if (numbers.categories.isNotEmpty)
      (false, _whereItWent(numbers)),
    if (numbers.months.length > 1) (true, _kept(numbers)),
    (true, _inTotal(numbers)),
    if (numbers.isNow && numbers.biggest.isNotEmpty)
      (
        false,
        ListCard(
          children: [
            const CardHeading('Biggest purchases'),
            for (final entry in numbers.biggest.take(3)) EntryRow(entry, today: numbers.money.today),
          ],
        ),
      ),
  ];

  /// Activity then shows what is behind a number. It lists all months, so this is only for the newest.
  VoidCallback? _seeEntries(MonthNumbers numbers, EntryKind kind, {String search = ''}) => numbers.isNow
      ? () => TabScope.of(context).goTo(
          AppTab.activity,
          activity: ActivityChoice(kind: kind, search: search),
        )
      : null;

  Widget _changed(MonthNumbers numbers) {
    final look = Look.of(context);
    return ListCard(
      children: [
        const CardHeading('What changed'),
        for (final change in numbers.changes)
          ListRow(
            icon: iconForCategory(change.category),
            name: change.category,
            detail: change.detail,
            amount: change.difference == 0 ? 'Same' : moreOrLess(change.difference),
            amountColor: change.difference > 0
                ? look.spendingText
                : change.difference == 0
                ? look.quietInk
                : look.ink,
            onTap: _seeEntries(numbers, EntryKind.spent, search: change.category),
          ),
      ],
    );
  }

  Widget _whereItWent(MonthNumbers numbers) {
    final shades = Look.of(context).spending;
    return ListCard(
      children: [
        const CardHeading('Where it went'),
        for (final (i, (category, amount)) in numbers.categories.indexed)
          ListRow(
            icon: iconForCategory(category),
            iconFill: ShareBar.shadeAt(i, shades),
            name: category,
            detail: '${(amount / numbers.total.spent * 100).round()}% of the month',
            amount: showTaka(amount),
            onTap: _seeEntries(numbers, EntryKind.spent, search: category),
          ),
      ],
    );
  }

  Widget _kept(MonthNumbers numbers) {
    final usual = numbers.usuallyKept;
    final about = usual == null
        ? ''
        : usual < 0
        ? ' You usually spend about ${showTaka(-usual)} more than comes in.'
        : ' You usually keep about ${showTaka(usual)}.';
    final notOver = numbers.isNow ? ' ${numbers.month.monthName} isn’t over.' : '';
    return ListCard(
      children: [
        const CardHeading('Kept each month'),
        KeptBars(months: numbers.months, chosen: numbers.month, onChoose: _choose),
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 10),
          child: Paragraph('Income minus spending.$about$notOver', color: Look.of(context).quietInk),
        ),
      ],
    );
  }

  Widget _inTotal(MonthNumbers numbers) {
    final (total, before) = (numbers.total, numbers.before);
    final moreIncome = before == null ? 0 : total.income - before.income;
    return ListCard(
      children: [
        CardHeading('${total.month.monthName} in total'),
        ListRow(
          icon: AppIcon.plus,
          name: 'Income',
          detail: before == null
              ? ''
              : moreIncome == 0
              ? 'Same as ${before.month.monthName}'
              : '${moreOrLess(moreIncome)} than ${before.month.monthName}',
          amount: showChange(total.income),
          amountColor: Look.of(context).incomeText,
          onTap: _seeEntries(numbers, EntryKind.income),
        ),
        ListRow(
          icon: AppIcon.minus,
          name: 'Spent',
          detail: total.income == 0 ? '' : '${(total.spent / total.income * 100).round()}% of your income',
          amount: showTaka(total.spent),
          onTap: _seeEntries(numbers, EntryKind.spent),
        ),
        if (numbers.keptApart > 0)
          ListRow(
            icon: AppIcon.gift,
            name: 'Interest, not income',
            detail: numbers.money.leftToGive > 0
                ? '${showTaka(numbers.money.leftToGive)} still to give away'
                : 'All given away',
            needsAnswer: numbers.money.leftToGive > 0,
            amount: showTaka(numbers.keptApart),
            amountColor: Look.of(context).quietInk,
            onTap: () => openPage(context, const GiveAwayPage()),
          ),
      ],
    );
  }
}
