import 'package:flutter/widgets.dart';

import '../coming_up/arrived.dart';
import '../coming_up/expected_page.dart';
import '../entries/ask.dart';
import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/changes.dart';
import '../money/days.dart';
import '../money/halal.dart';
import '../money/investment.dart';
import '../money/money_store.dart';
import '../money/taka.dart';
import '../shared/ask_amount.dart';
import '../shared/big_button.dart';
import '../shared/detail_page.dart';
import '../shared/open_page.dart';
import '../shared/segments.dart';
import '../shared/small_parts.dart';
import '../shared/split_page.dart';
import '../shared/when_sheet.dart';
import 'add_investment.dart';
import 'investments_card.dart';

/// All investments together.
class InvestedPage extends StatelessWidget {
  const InvestedPage({super.key});

  @override
  Widget build(BuildContext context) {
    final money = MoneyScope.of(context).now;
    final running = [...money.investments.where((i) => !i.isFinished)];
    final finished = [...money.investments.where((i) => i.isFinished)];
    final putIn = running.fold(0, (sum, i) => sum + i.putIn);
    final gain = money.invested - putIn;
    final change = gain == 0 ? '' : ' It’s ${showTaka(gain.abs())} ${gain > 0 ? 'up' : 'down'} so far.';
    return DetailPage(
      title: 'Invested',
      amount: showTaka(money.invested),
      subtitle: running.isEmpty
          ? 'Nothing yet.'
          : 'You put in ${showTaka(putIn)}.$change Kept out of your total, because you can’t spend it today.',
      children: [
        if (running.isNotEmpty) InvestmentsCard(investments: running, hasHeading: false),
        if (finished.isNotEmpty)
          ListCard(
            children: [
              const CardHeading('Finished'),
              for (final one in finished)
                ListRow(
                  icon: AppIcon.check,
                  name: one.name,
                  detail: one.detail,
                  amount: showTaka(one.paidOut!),
                  hasArrow: true,
                  onTap: () => openPage(context, InvestmentPage(one.name)),
                ),
            ],
          ),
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
class InvestmentPage extends StatelessWidget implements AboutOne {
  const InvestmentPage(this.name, {super.key});

  final String name;

  @override
  Object get one => name;

  @override
  Widget build(BuildContext context) {
    final money = MoneyScope.of(context).now;
    final one = money.investments.where((i) => i.name == name).firstOrNull;
    if (one == null) return const DetailPage(title: 'This investment was removed');
    return DetailPage(
      title: one.isFinished ? '$name paid you' : name,
      amount: showTaka(one.paidOut ?? one.value),
      subtitle: _subtitle(one),
      children: [
        if (!one.isFinished)
          // A provident fund pays out once the person left the job.
          one.kind == InvestmentKind.hasEnd || (one.isProvidentFund && one.stoppedOn != null)
              ? BigButton('It paid out', onTap: () => _paidOut(context, one))
              : BigButton('Update what it’s worth', onTap: () => askWorth(context, one)),
        ListCard(children: [const CardHeading('Details'), ..._details(context, one)]),
        if (one.payments.isNotEmpty || one.fromSalary.isNotEmpty)
          ListCard(
            children: [
              const CardHeading('Payments in'),
              for (final (day, amount) in one.fromSalary)
                ListRow(icon: AppIcon.minus, name: day.longName, detail: 'From your salary', amount: showTaka(amount)),
              for (final (day, amount) in one.payments)
                ListRow(
                  icon: AppIcon.minus,
                  name: day.longName,
                  detail: one.fromAccount == null ? '' : 'From ${one.fromAccount}',
                  amount: showTaka(amount),
                ),
            ],
          ),
        if (money.isHalal) _isItHalal(context, one),
        ListCard(
          children: [
            const CardHeading('This investment'),
            if (one.isProvidentFund && one.stoppedOn == null && !one.isFinished)
              ListRow(
                icon: AppIcon.minus,
                name: 'Stop adding each month',
                detail: 'For when you leave the job',
                hasArrow: true,
                onTap: () {
                  final store = MoneyScope.read(context);
                  store.change(
                    store.now.withInvestment(one.stoppedAdding(store.now.today)),
                    notice: 'Nothing more is added to $name',
                  );
                },
              ),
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
    if (one.isFinished) {
      return one.gain >= 0
          ? '${showTaka(one.gain)} more than you put in'
          : '${showTaka(-one.gain)} less than you put in';
    }
    if (one.kind == InvestmentKind.hasEnd) return 'What you put in. Profit counts when it arrives.';
    if (one.worth == null) return 'What you put in. Add what it’s worth now.';
    if (one.gain == 0) return 'The same as you put in';
    return '${showTaka(one.gain.abs())} ${one.gain > 0 ? 'more' : 'less'} than you put in';
  }

  Widget _isItHalal(BuildContext context, Investment one) => ListCard(
    children: [
      const CardHeading('Is it halal?'),
      Segments<bool?>(
        current: one.isHalal,
        onChoose: (isHalal) {
          final store = MoneyScope.read(context);
          store.change(store.now.withInvestment(one.withHalal(isHalal)));
        },
        options: const [Segment(true, 'Halal'), Segment(false, 'Not halal'), Segment(null, 'Not sure')],
      ),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Paragraph('This is your decision. Sumbeam only keeps your answer.', color: Look.of(context).quietInk),
      ),
    ],
  );

  void _paidOut(BuildContext context, Investment one) =>
      askPayout(context, one, into: one.fromAccount ?? MoneyScope.read(context).now.mainAccount);

  List<Widget> _details(BuildContext context, Investment one) => [
    ListRow(
      icon: AppIcon.plus,
      name: 'You put in',
      detail: one.isFinished ? 'In all' : 'So far',
      amount: showTaka(one.putIn),
      onTap: one.isFinished ? null : () => _askPutIn(context, one),
    ),
    if (one.isProvidentFund)
      ListRow(
        icon: AppIcon.chart,
        name: 'Each month',
        detail: switch (one.monthlyDay) {
          _ when one.stoppedOn != null => 'Stopped ${one.stoppedOn!.shortName}',
          null => 'With your salary',
          final day => 'On day $day, from your salary',
        },
        amount: one.monthly == null ? 'Add' : showTaka(one.monthly!),
        onTap: one.stoppedOn != null
            ? null
            : () => askFundMonthly(
                context,
                one,
                onChoose: (monthly, day) {
                  final store = MoneyScope.read(context);
                  store.change(
                    store.now.withInvestment(one.withFundMonthly(monthly, day, store.now.today)),
                    notice: 'Amount changed',
                  );
                },
              ),
      ),
    if (one.kind == InvestmentKind.monthly)
      ListRow(
        icon: AppIcon.chart,
        name: 'Each month',
        detail: one.monthlyDay == null ? 'Not set yet' : 'On day ${one.monthlyDay}, moved, not spent',
        amount: one.monthly == null ? 'Add' : showTaka(one.monthly!),
        onTap: () => _askMonthly(context, one),
      ),
    if (one.kind == InvestmentKind.hasEnd && !one.isFinished) ...[
      ListRow(
        icon: AppIcon.calendar,
        name: 'Ends',
        detail: one.startedOn == null ? '' : 'Started ${one.startedOn!.longName}',
        amount: switch (one.endsOn) {
          null => 'Add',
          final day => one.endIsRough ? '${day.shortMonth} ${day.year}' : day.shortName,
        },
        onTap: () => _askEnd(context, one),
      ),
      if (one.endsOn != null)
        ListRow(
          icon: AppIcon.plus,
          name: 'Payout you expect',
          detail: 'Shows in Coming up',
          amount: one.expected == null ? 'Not sure' : showTaka(one.expected!),
          onTap: () => openPage(context, ExpectedPage(one.name)),
        ),
    ],
    if (one.kind != InvestmentKind.hasEnd)
      ListRow(
        icon: AppIcon.clock,
        name: 'Last checked',
        detail: 'You type this in yourself',
        amount: one.checkedOn?.shortName ?? 'Not yet',
      ),
  ];

  void _askPutIn(BuildContext context, Investment one) {
    final store = MoneyScope.read(context);
    openFullPage(
      context,
      AskAmount(
        title: 'You put in, so far',
        help: (_) => 'Everything you’ve paid into it. Profit goes in later.',
        start: one.putIn,
        onSave: (putIn) => store.change(store.now.withInvestment(one.withPutIn(putIn)), notice: 'Amount changed'),
      ),
    );
  }

  /// How much, then the day, then the account. The next one then shows in Coming up.
  void _askMonthly(BuildContext context, Investment one) {
    final store = MoneyScope.read(context);
    openFullPage(
      context,
      AskAmount(
        title: '${one.name} each month',
        help: (_) => 'It counts as money moved, not spent.',
        start: one.monthly,
        onSave: (monthly) => askDateOfMonth(
          context,
          chosen: one.monthlyDay,
          onChoose: (date) => askAccount(
            context,
            title: 'From which account?',
            chosen: one.fromAccount,
            withCards: false,
            onChoose: (from) => store.change(
              store.now.withInvestment(one.withMonthly(monthly, date: date, from: from)),
              notice: 'Added to Coming up',
            ),
          ),
        ),
      ),
    );
  }

  void _askEnd(BuildContext context, Investment one) {
    final store = MoneyScope.read(context);
    askWhen(
      context,
      today: store.now.today,
      onChoose: (chosen) => store.change(
        store.now.withInvestment(
          one.withEnd(endsOn: chosen?.day, isRough: chosen?.isRough ?? false, expected: one.expected),
        ),
        notice: chosen == null ? 'No end date for now' : 'It ends ${chosen.inSentence(store.now.today)}',
      ),
    );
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
