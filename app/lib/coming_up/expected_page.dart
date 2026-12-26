import 'package:flutter/widgets.dart';

import '../entries/ask.dart';
import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/coming_up.dart';
import '../money/expected.dart';
import '../money/investment.dart';
import '../money/money_store.dart';
import '../money/my_money.dart';
import '../money/plan_changes.dart';
import '../money/taka.dart';
import '../shared/ask_amount.dart';
import '../shared/big_button.dart';
import '../shared/detail_page.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';
import '../shared/split_page.dart';
import 'arrived.dart';
import 'salary_day_page.dart';

/// One sum of money the person waits for.
class ExpectedPage extends StatelessWidget implements AboutOne {
  const ExpectedPage(this.name, {super.key});

  final String name;

  @override
  Object get one => name;

  @override
  Widget build(BuildContext context) {
    final money = MoneyScope.of(context).now;
    final one = money.expectedCalled(name);
    if (one == null) return const DetailPage(title: 'Not expected any more');
    final amount = one.amount;
    final isLate = money.daysLate(one) > 0;
    return DetailPage(
      title: one.isSalary ? 'Your next salary' : 'Expected from $name',
      amount: amount == null ? null : showTaka(amount),
      subtitle: '${_whenSentence(one, money)} It joins your total when it arrives.',
      children: [
        if (isLate)
          ButtonPair(
            BigButton('It arrived', onTap: () => askArrived(context, one)),
            BigButton('Something changed', isMain: false, onTap: () => askWhatHappened(context, one)),
          )
        else
          BigButton('It arrived', onTap: () => askArrived(context, one)),
        ListCard(children: [const CardHeading('Details'), ..._details(context, one, money)]),
        if (one.investment case final investment?) _WhenItArrives(investment, amount),
        Paragraph(
          'Sumbeam watches your emails and SMS for it. If it isn’t sure, it asks in Inbox.',
          color: Look.of(context).quietInk,
        ),
        ListCard(
          children: [
            const CardHeading('Not coming?'),
            ListRow(
              icon: AppIcon.trash,
              name: 'Stop expecting it',
              detail: one.investment == null ? 'You can undo it' : 'The investment stays',
              hasArrow: true,
              onTap: () {
                stopExpecting(context, one);
                Navigator.pop(context);
              },
            ),
          ],
        ),
      ],
    );
  }

  String _whenSentence(Expected one, MyMoney money) {
    final due = one.when;
    if (due == null) return 'No date yet.';
    final day = due.inSentence(money.today);
    final late = money.daysLate(one);
    if (late > 0) return 'It was due $day, ${late == 1 ? '1 day' : '$late days'} ago.';
    return one.investment != null && one.amount != null ? 'An estimate, due $day.' : 'Due $day.';
  }

  List<Widget> _details(BuildContext context, Expected one, MyMoney money) {
    final store = MoneyScope.read(context);
    return [
      ListRow(
        icon: AppIcon.note,
        name: 'Amount',
        detail: one.investment == null ? '' : 'An estimate is fine',
        amount: one.amount == null ? 'Not sure' : showTaka(one.amount!),
        hasArrow: true,
        onTap: () => openFullPage(
          context,
          AskAmount(
            title: 'How much do you expect?',
            help: (_) => 'A rough amount is fine.',
            start: one.amount,
            onUnsure: () => store.change(store.now.withExpected(one.withAmount(null)), notice: 'Amount left open'),
            onSave: (amount) => store.change(store.now.withExpected(one.withAmount(amount)), notice: 'Amount saved'),
          ),
        ),
      ),
      ListRow(
        icon: AppIcon.calendar,
        name: 'When',
        detail: [
          if (one.when case final due?) due.name(money.today) else 'Not sure',
          if (one.everyMonth) 'every month',
        ].join(', '),
        hasArrow: true,
        onTap: () => one.isSalary ? openPage(context, const SalaryDayPage()) : askNewWhen(context, one),
      ),
      ListRow(
        icon: AppIcon.wallet,
        name: 'Goes into',
        detail: one.into,
        hasArrow: true,
        onTap: () => askAccount(
          context,
          chosen: one.into,
          withCards: false,
          onChoose: (into) => store.change(store.now.withExpected(one.copyWith(into: into)), notice: 'Now into $into'),
        ),
      ),
    ];
  }
}

/// Money put in comes back as a move, so it is never income.
class _WhenItArrives extends StatelessWidget {
  const _WhenItArrives(this.investment, this.amount);

  final Investment investment;
  final int? amount;

  @override
  Widget build(BuildContext context) {
    final profit = (amount ?? 0) - investment.putIn;
    return ListCard(
      children: [
        const CardHeading('When it arrives'),
        ListRow(
          icon: AppIcon.swap,
          name: 'The ${showTaka(investment.putIn)} you put in',
          detail: 'Moves back, so it isn’t income',
        ),
        ListRow(
          icon: AppIcon.plus,
          name: profit > 0 ? 'The rest, about ${showTaka(profit)}' : 'Anything above that',
          detail: 'Counts as income',
        ),
      ],
    );
  }
}
