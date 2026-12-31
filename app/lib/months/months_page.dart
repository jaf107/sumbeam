import 'package:flutter/widgets.dart';

import '../activity/activity_days.dart';
import '../halal/give_away_page.dart';
import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/days.dart';
import '../money/entry.dart';
import '../money/halal.dart';
import '../money/loans.dart';
import '../money/my_money.dart';
import '../money/money_store.dart';
import '../money/taka.dart';
import '../shared/bottom_bar.dart';
import '../shared/detail_page.dart';
import '../shared/entry_row.dart';
import '../shared/open_page.dart';
import '../shared/room.dart';
import '../shared/same_height.dart';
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
    final money = MoneyScope.of(context).now;
    final numbers = MonthNumbers(money, month: _month);
    // All of them, so there is room for the longest and nothing moves when another month is chosen.
    final all = [
      for (final m in numbers.months) m.month == numbers.month ? numbers : MonthNumbers(money, month: m.month),
    ];
    Widget steady(Widget Function(MonthNumbers) part) =>
        SameHeight(index: all.indexOf(numbers), children: [for (final one in all) part(one)]);

    final hasKeptApart = all.any((one) => one.keptApart > 0);
    final summary = [
      ListCard(children: [const CardHeading('Day by day'), steady(RunningChart.new)]),
      if (all.length > 1) _kept(numbers, steady),
      ListCard(
        children: [
          steady((one) => CardHeading('${one.month.monthName} in total')),
          steady(_income),
          steady(_spent),
          // In every month, also in one without any.
          if (hasKeptApart) steady(_keptApart),
        ],
      ),
      if (money.owedToYou > 0 || money.youOwe > 0 || money.officeOwes > 0) _loans(money),
    ];
    // Their length differs from month to month, so nothing stands below them.
    final lists = steady(_lists);
    return DetailPage(
      width: 1120,
      title: numbers.title,
      titleMayWrap: true,
      subtitle: numbers.subtitle.isEmpty ? null : numbers.subtitle,
      otherHeadings: [
        for (final one in all)
          if (one != numbers) (one.title, one.subtitle),
      ],
      children: [
        if (all.length > 1)
          Segments(
            options: [for (final m in numbers.months) Segment(m.month, m.month.shortMonth)],
            current: numbers.month,
            onChoose: _choose,
          ),
        if (Room.of(context).isWide)
          LayoutBuilder(
            builder: (context, space) => space.maxWidth < 640
                ? _column([...summary, lists])
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 20,
                    children: [
                      Expanded(child: _column(summary)),
                      Expanded(child: lists),
                    ],
                  ),
          )
        else ...[
          ...summary,
          lists,
        ],
      ],
    );
  }

  Widget _column(List<Widget> cards) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: Room.of(context).isWide ? 20 : 12,
    children: cards,
  );

  Widget _lists(MonthNumbers numbers) => _column([
    if (numbers.before != null) _changed(numbers) else if (numbers.categories.isNotEmpty) _whereItWent(numbers),
    if (numbers.isNow && numbers.biggest.isNotEmpty)
      ListCard(
        children: [
          const CardHeading('Biggest purchases'),
          for (final entry in numbers.biggest.take(3)) EntryRow(entry, today: numbers.money.today),
        ],
      ),
  ]);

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
            icon: MoneyScope.of(context).now.iconOf(change.category),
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
            icon: MoneyScope.of(context).now.iconOf(category),
            iconFill: ShareBar.shadeAt(i, shades),
            name: category,
            detail: '${(amount / numbers.total.spent * 100).round()}% of the month',
            amount: showTaka(amount),
            onTap: _seeEntries(numbers, EntryKind.spent, search: category),
          ),
      ],
    );
  }

  Widget _kept(MonthNumbers numbers, Widget Function(Widget Function(MonthNumbers) part) steady) => ListCard(
    children: [
      const CardHeading('Kept each month'),
      KeptBars(months: numbers.months, chosen: numbers.month, onChoose: _choose),
      Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 10),
        child: steady((one) => Paragraph(_keptText(one), color: Look.of(context).quietInk)),
      ),
    ],
  );

  String _keptText(MonthNumbers numbers) {
    final usual = numbers.usuallyKept;
    final about = usual == null
        ? ''
        : usual < 0
        ? ' You usually spend about ${showTaka(-usual)} more than comes in.'
        : ' You usually keep about ${showTaka(usual)}.';
    final notOver = numbers.isNow ? ' ${numbers.month.monthName} isn’t over.' : '';
    return 'Income minus spending.$about$notOver';
  }

  Widget _income(MonthNumbers numbers) {
    final (total, before) = (numbers.total, numbers.before);
    final moreIncome = before == null ? 0 : total.income - before.income;
    return ListRow(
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
    );
  }

  Widget _spent(MonthNumbers numbers) {
    final total = numbers.total;
    return ListRow(
      icon: AppIcon.minus,
      name: 'Spent',
      detail: total.income == 0 ? '' : '${(total.spent / total.income * 100).round()}% of your income',
      amount: showTaka(total.spent),
      onTap: _seeEntries(numbers, EntryKind.spent),
    );
  }

  /// What is owed today, whichever month is chosen. Loans and work costs are never income or spending, so they stand
  /// apart.
  Widget _loans(MyMoney money) {
    final look = Look.of(context);
    void see(String search) => TabScope.of(context).goTo(AppTab.activity, activity: ActivityChoice(search: search));
    return ListCard(
      children: [
        const CardHeading('Owed'),
        ListRow(
          icon: AppIcon.people,
          name: 'Owed to you',
          detail: 'Lent, not spending',
          amount: showTaka(money.owedToYou),
          amountColor: look.incomeText,
          hasLine: false,
          onTap: () => see('Lent'),
        ),
        if (money.officeOwes > 0)
          ListRow(
            icon: AppIcon.work,
            name: 'Office owes',
            detail: 'Work, not spending',
            amount: showTaka(money.officeOwes),
            amountColor: look.incomeText,
            onTap: () => see('Work'),
          ),
        ListRow(
          icon: AppIcon.person,
          name: 'You owe',
          detail: 'Borrowed, not income',
          amount: showTaka(money.youOwe),
          amountColor: look.spendingText,
          onTap: () => see('Borrowed'),
        ),
      ],
    );
  }

  Widget _keptApart(MonthNumbers numbers) {
    final waits = numbers.keptApart > 0 && numbers.money.leftToGive > 0;
    return ListRow(
      icon: AppIcon.gift,
      name: 'Interest, not income',
      detail: numbers.keptApart == 0
          ? 'None this month'
          : waits
          ? '${showTaka(numbers.money.leftToGive)} still to give away'
          : 'All given away',
      needsAnswer: waits,
      amount: showTaka(numbers.keptApart),
      amountColor: Look.of(context).quietInk,
      onTap: () => openPage(context, const GiveAwayPage()),
    );
  }
}
