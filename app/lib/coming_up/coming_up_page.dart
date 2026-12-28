import 'package:flutter/widgets.dart';

import '../entries/entry_page.dart';
import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/coming_up.dart';
import '../money/days.dart';
import '../money/entry.dart';
import '../money/expected.dart';
import '../money/found_monthly.dart';
import '../money/money_store.dart';
import '../money/my_money.dart';
import '../money/taka.dart';
import '../shared/detail_page.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';
import 'add_bill.dart';
import 'add_expected.dart';
import 'bill_sheet.dart';
import 'expected_page.dart';
import 'found_bill_card.dart';
import 'open_coming.dart';
import 'salary_day_page.dart';

/// Everything still to come in and to go out.
class ComingUpPage extends StatelessWidget {
  const ComingUpPage({super.key});

  @override
  Widget build(BuildContext context) {
    final money = MoneyScope.of(context).now;
    final month = money.today.firstOfMonth;
    final arrived = latestFirst(money.entries.where((e) => e.wasExpected && e.day.firstOfMonth == month));
    final notThisMonth = [...money.bills.where((b) => b.isDone(money.today))];
    return DetailPage(
      title: 'Coming up',
      subtitle: 'What’s still to come isn’t in your total.',
      children: [
        _ComingInCard(money),
        if (arrived.isNotEmpty) _ArrivedCard(arrived, today: money.today),
        for (final found in money.foundBills) FoundBillCard(found),
        _GoingOutCard(money.goingOut),
        if (notThisMonth.isNotEmpty)
          ListCard(
            children: [
              const CardHeading('Not this month'),
              for (final bill in notThisMonth)
                ListRow(
                  icon: bill.icon,
                  name: bill.name,
                  detail: bill.doneBecause!,
                  amount: showTaka(bill.amount),
                  amountColor: Look.of(context).quietInk,
                  onTap: () => showBill(context, bill),
                ),
            ],
          ),
      ],
    );
  }
}

class _ComingInCard extends StatelessWidget {
  const _ComingInCard(this.money);

  final MyMoney money;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final all = money.comingIn;
    // A total that leaves out an unknown amount would be wrong.
    final isComplete = all.isNotEmpty && all.every((e) => e.amount != null);
    final total = all.fold(0, (sum, e) => sum + (e.amount ?? 0));
    return ListCard(
      children: [
        CardHeading('Coming in', badges: [if (isComplete) Badge(showTaka(total), look.income[1])]),
        for (final one in all)
          ListRow(
            icon: one.investment == null ? AppIcon.plus : AppIcon.calendar,
            name: one.name,
            detail: _detail(one),
            needsAnswer: money.lateToAsk.contains(one),
            amount: one.amount == null ? 'Not sure' : showChange(one.amount!),
            amountColor: one.amount == null ? look.quietInk : look.incomeText,
            onTap: () => openPage(context, ExpectedPage(one.name)),
          ),
        if (money.salary == null)
          ListRow(
            icon: AppIcon.calendar,
            name: 'Salary day',
            detail: 'Not fixed',
            hasArrow: true,
            onTap: () => openPage(context, const SalaryDayPage()),
          ),
        ListRow(
          icon: AppIcon.plus,
          name: 'Add money you expect',
          detail: 'A payout, a refund, freelance work',
          hasArrow: true,
          onTap: () => openFullPage(context, const AddExpected()),
        ),
      ],
    );
  }

  String _detail(Expected one) {
    if (money.isAskedAbout(one.name)) return 'Is it here? Answer in Inbox';
    final due = one.when;
    if (due == null) return 'No date yet';
    final late = money.daysLate(one);
    if (late > 0) return '${lateWords(late)}, expected ${due.day.longName}';
    final how = one.everyMonth
        ? ', every month'
        : one.investment != null
        ? ', when it ends'
        : '';
    return '${due.name(money.today)}$how';
  }
}

class _ArrivedCard extends StatelessWidget {
  const _ArrivedCard(this.arrived, {required this.today});

  final List<Entry> arrived;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    return ListCard(
      children: [
        const CardHeading('Arrived this month'),
        for (final entry in arrived)
          ListRow(
            icon: AppIcon.check,
            name: entry.shownName,
            detail: [
              if (entry.day == today) 'Today' else entry.day.longName,
              if (entry.kind == EntryKind.moved) 'moved back' else 'income',
            ].join(', '),
            amount: showTaka(entry.amount),
            onTap: () => openPage(context, EntryPage(entry.id)),
          ),
      ],
    );
  }
}

class _GoingOutCard extends StatelessWidget {
  const _GoingOutCard(this.all);

  final List<ComingUp> all;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final total = all.fold(0, (sum, c) => sum + c.amount);
    return ListCard(
      children: [
        CardHeading('Going out', badges: [if (total > 0) Badge(showTaka(total), look.spending[1])]),
        if (all.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Paragraph('Nothing is due.', color: look.quietInk),
          ),
        for (final coming in all) ComingRow(coming, detail: goingOutDetail(coming)),
        ListRow(
          icon: AppIcon.plus,
          name: 'Add a monthly bill',
          detail: 'Rent, tuition, internet',
          hasArrow: true,
          onTap: () => openFullPage(context, const AddBill()),
        ),
      ],
    );
  }
}
