import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../money/changes.dart';
import '../money/days.dart';
import '../money/investment.dart';
import '../money/money_store.dart';
import '../money/taka.dart';
import '../shared/ask_amount.dart';
import '../shared/big_button.dart';
import '../shared/detail_page.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';
import 'add_investment.dart';
import 'investments_card.dart';

/// All investments together.
class InvestedPage extends StatelessWidget {
  const InvestedPage({super.key});

  @override
  Widget build(BuildContext context) {
    final money = MoneyScope.of(context).now;
    final putIn = money.investments.fold(0, (sum, i) => sum + i.putIn);
    final gain = money.invested - putIn;
    final change = gain == 0 ? '' : ' It’s ${showTaka(gain.abs())} ${gain > 0 ? 'up' : 'down'} so far.';
    return DetailPage(
      title: 'Invested',
      amount: showTaka(money.invested),
      subtitle: money.investments.isEmpty
          ? 'Nothing yet.'
          : 'You put in ${showTaka(putIn)}.$change Kept out of your total, because you can’t spend it today.',
      children: [
        if (money.investments.isNotEmpty) InvestmentsCard(investments: money.investments, hasHeading: false),
        ListCard(
          children: [
            ListRow(
              icon: AppIcon.plus,
              name: 'Add an investment',
              detail: 'Fund, DPS, farm project or shares',
              hasLine: false,
              hasArrow: true,
              onTap: () => openFullPage(context, const AddInvestment()),
            ),
          ],
        ),
      ],
    );
  }
}

/// One investment: what went in, and what it is worth now.
class InvestmentPage extends StatelessWidget {
  const InvestmentPage(this.name, {super.key});

  final String name;

  @override
  Widget build(BuildContext context) {
    final money = MoneyScope.of(context).now;
    final one = money.investments.where((i) => i.name == name).firstOrNull;
    if (one == null) return const DetailPage(title: 'This investment was removed');
    return DetailPage(
      title: name,
      amount: showTaka(one.value),
      subtitle: _subtitle(one),
      children: [
        if (one.kind != InvestmentKind.hasEnd) BigButton('Update what it’s worth', onTap: () => askWorth(context, one)),
        ListCard(children: [const CardHeading('Details'), ..._details(one)]),
        if (one.payments.isNotEmpty)
          ListCard(
            children: [
              const CardHeading('Payments in'),
              for (final (day, amount) in one.payments)
                ListRow(
                  icon: AppIcon.minus,
                  name: day.longName,
                  detail: one.fromAccount == null ? '' : 'From ${one.fromAccount}',
                  amount: showTaka(amount),
                ),
            ],
          ),
        ListCard(
          children: [
            const CardHeading('This investment'),
            ListRow(
              icon: AppIcon.trash,
              name: 'Stop tracking it',
              detail: 'Its old entries stay',
              hasArrow: true,
              onTap: () {
                final store = MoneyScope.read(context);
                store.change(store.now.withoutInvestment(name), notice: '$name removed');
                Navigator.pop(context);
              },
            ),
          ],
        ),
      ],
    );
  }

  String _subtitle(Investment one) {
    if (one.kind == InvestmentKind.hasEnd) return 'What you put in. Profit counts when it arrives.';
    if (one.worth == null) return 'What you put in. Add what it’s worth now.';
    if (one.gain == 0) return 'The same as you put in';
    return '${showTaka(one.gain.abs())} ${one.gain > 0 ? 'more' : 'less'} than you put in';
  }

  List<Widget> _details(Investment one) {
    final (monthly, day, endsOn, startedOn, expected) = (
      one.monthly,
      one.monthlyDay,
      one.endsOn,
      one.startedOn,
      one.expected,
    );
    return [
      ListRow(icon: AppIcon.plus, name: 'You put in', detail: 'So far', amount: showTaka(one.putIn)),
      if (monthly != null)
        ListRow(
          icon: AppIcon.chart,
          name: 'Each month',
          detail: [if (day != null) 'On day $day', 'moved, not spent'].join(', '),
          amount: showTaka(monthly),
        ),
      if (endsOn != null)
        ListRow(
          icon: AppIcon.calendar,
          name: 'Ends',
          detail: startedOn == null ? '' : 'Started ${startedOn.longName}',
          amount: endsOn.shortName,
        ),
      if (expected != null)
        ListRow(
          icon: AppIcon.plus,
          name: 'Payout you expect',
          detail: 'Shows in Coming up',
          amount: showTaka(expected),
        ),
      if (one.kind != InvestmentKind.hasEnd)
        ListRow(
          icon: AppIcon.clock,
          name: 'Last checked',
          detail: 'You type this in yourself',
          amount: one.checkedOn?.shortName ?? 'Not yet',
        ),
    ];
  }
}

/// Funds and gold send no messages, so the person types what they are worth.
void askWorth(BuildContext context, Investment one) {
  final store = MoneyScope.read(context);
  openFullPage(
    context,
    AskAmount(
      title: '${one.name} is worth',
      help: (_) => 'Copy it from the fund’s app or statement.',
      start: one.worth,
      onSave: (worth) =>
          store.change(store.now.withInvestment(one.withWorth(worth, store.now.today)), notice: 'Value saved'),
    ),
  );
}
