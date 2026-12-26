import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/account.dart';
import '../money/card_fee.dart';
import '../money/changes.dart';
import '../money/days.dart';
import '../money/fee_year.dart';
import '../money/money_store.dart';
import '../money/taka.dart';
import '../shared/big_button.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';
import 'ask_fee.dart';
import 'fee_rule_page.dart';
import 'what_counts_page.dart';

/// On a card's page: how far the person is towards paying no yearly fee.
class AnnualFeeCard extends StatelessWidget {
  const AnnualFeeCard(this.card, {super.key});

  final Account card;

  @override
  Widget build(BuildContext context) {
    final year = MoneyScope.of(context).now.feeYearOf(card);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        if (year != null && (year.shouldReverse || year.wasReversed || year.wasKept)) _LastFee(card, year),
        ListCard(
          children: [
            const CardHeading('Annual fee'),
            if (year == null)
              ListRow(
                icon: AppIcon.card,
                name: 'Can this fee be waived?',
                detail: 'Many cards waive it if you use them enough',
                hasArrow: true,
                onTap: () => askHowWaived(context, card),
              )
            else if (year.fee.hasNoFee)
              ..._noFee(context, year)
            else
              ..._progress(context, year),
          ],
        ),
      ],
    );
  }

  List<Widget> _noFee(BuildContext context, FeeYear year) => [
    ListRow(
      icon: AppIcon.check,
      name: year.title,
      detail: year.detail,
      needsAnswer: year.hasSurprise,
      hasArrow: !year.hasSurprise,
      onTap: year.hasSurprise ? null : () => askHowWaived(context, card),
    ),
    if (year.hasSurprise) ...[
      const Paragraph('You said this card has no fee.'),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: ButtonPair(
          BigButton('Yes, it ended', onTap: () => askHowWaived(context, card)),
          BigButton(
            'No, a mistake',
            isMain: false,
            onTap: () => _save(context, year.fee.copyWith(isChargeWrong: true), 'Ask the bank to reverse it'),
          ),
        ),
      ),
    ],
  ];

  List<Widget> _progress(BuildContext context, FeeYear year) => [
    Semantics(
      container: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 2,
        children: [
          Text(year.title, style: wordsStyle(context, WordSize.body, heavy: true)),
          Row(
            spacing: 6,
            children: [
              if (year.canAsk || year.canRedeem || year.isBehind) const AlertDot(),
              Expanded(
                child: Text(year.detail, style: wordsStyle(context, WordSize.small, color: Look.of(context).quietInk)),
              ),
            ],
          ),
          _ProgressBar(year.share),
        ],
      ),
    ),
    if (year.advice.isNotEmpty)
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Paragraph(year.advice, color: Look.of(context).quietInk),
      ),
    if (year.canRedeem)
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: ButtonPair(
          BigButton('I’ve redeemed them', onTap: () => _save(context, year.fee.copyWith(isRedeemed: true), 'Saved')),
          BigButton(
            'Update points',
            isMain: false,
            onTap: () => askHave(context, card, isSecond: year.main == year.fee.second),
          ),
        ),
      )
    else if (year.isReached && year.main!.by != FeeCount.points && !year.fee.isWaived)
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: BigButton(
          'The bank waived it',
          onTap: () => _save(context, year.fee.copyWith(isWaived: true), 'Fee waived'),
        ),
      ),
    ListRow(
      icon: AppIcon.list,
      name: 'What counts',
      detail: year.main!.by == FeeCount.points ? 'The points you typed' : 'Sumbeam’s count, not the bank’s',
      hasArrow: true,
      onTap: () => openPage(context, WhatCountsPage(card.name)),
    ),
    ListRow(
      icon: AppIcon.gear,
      name: 'Your rule',
      detail: [for (final (i, one) in year.fee.targets.indexed) i == 0 ? one.by.name : one.by.name.toLowerCase()]
          .join(' or '),
      hasArrow: true,
      onTap: () => openPage(context, FeeRulePage(card.name)),
    ),
  ];

  void _save(BuildContext context, CardFee fee, String notice) {
    final store = MoneyScope.read(context);
    store.change(store.now.withFee(card.name, fee), notice: notice);
  }
}

/// A fee that shouldn't have been charged. When the bank takes it back, it isn't spending any more.
class _LastFee extends StatelessWidget {
  const _LastFee(this.card, this.year);

  final Account card;
  final FeeYear year;

  @override
  Widget build(BuildContext context) {
    final charge = year.charge!;
    final store = MoneyScope.read(context);
    return ListCard(
      children: [
        const CardHeading('Last year’s fee'),
        if (year.wasReversed)
          const ListRow(icon: AppIcon.check, name: 'Fee waived', detail: 'The bank took it back, so it isn’t spending')
        else
          ListRow(
            icon: AppIcon.bill,
            name: '${showTaka(charge.amount)} charged on ${charge.day.longName}',
            detail: year.wasKept
                ? 'You told Sumbeam the bank kept it'
                : year.fee.hasNoFee
                ? 'You said this card has no fee'
                : 'You reached the target by our count',
            needsAnswer: !year.wasKept,
          ),
        if (year.shouldReverse) ...[
          const Paragraph('Ask the bank to reverse it.'),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: ButtonPair(
              BigButton(
                'It was reversed',
                onTap: () => store.change(
                  store.now
                      .withChanged(charge, charge.copyWith(paidBack: charge.wholeAmount))
                      .withFee(card.name, year.fee),
                  notice: 'Fee waived',
                ),
              ),
              BigButton(
                'They kept it',
                isMain: false,
                onTap: () => store.change(
                  store.now.withFee(card.name, year.fee.copyWith(keptCharge: charge.id)),
                  notice: 'Saved. The fee counts as spending.',
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar(this.share);

  /// From 0 to 1.
  final double share;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Container(
      height: 12,
      margin: const EdgeInsets.symmetric(vertical: 8),
      alignment: Alignment.centerLeft,
      decoration: look.box(look.tint, corner: 6, outlineWidth: 1.5),
      child: FractionallySizedBox(
        widthFactor: share,
        heightFactor: 1,
        child: DecoratedBox(decoration: look.box(look.main.color, corner: 6, outlineWidth: 1.5)),
      ),
    );
  }
}
