import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/account.dart';
import '../money/card_fee.dart';
import '../money/days.dart';
import '../money/entry.dart';
import '../money/fee_year.dart';
import '../money/money_store.dart';
import '../money/taka.dart';
import '../shared/detail_page.dart';
import '../shared/small_parts.dart';
import '../shared/switch_row.dart';
import 'ask_fee.dart';

/// Every purchase behind the count. The person can leave any of them out.
class WhatCountsPage extends StatelessWidget {
  const WhatCountsPage(this.cardName, {super.key});

  final String cardName;

  @override
  Widget build(BuildContext context) {
    final store = MoneyScope.of(context);
    final card = store.now.accountCalled(cardName);
    final year = card == null ? null : store.now.feeYearOf(card);
    if (card == null || year == null || year.fee.hasNoFee) {
      return DetailPage(title: 'What counts', subtitle: 'No rule for $cardName.');
    }
    final fee = year.fee;
    final target = fee.target!;
    final isPoints = fee.targets.every((one) => one.by == FeeCount.points);
    final otherCards = [...store.now.accounts.where((a) => a.isCard && a.name != cardName)];
    return DetailPage(
      title: 'What counts',
      subtitle: isPoints
          ? 'Your bank keeps the points. Type them here now and then.'
          : 'Purchases count. Cash, fees, card bills and bKash top-ups don’t.',
      children: [
        ListCard(
          children: [
            ListRow(
              icon: AppIcon.list,
              name: 'So far this year',
              detail: fee.isUnsure
                  ? 'At least ${inWords(target.by, year.have(target))}'
                  : inWords(target.by, year.have(target)),
              hasLine: false,
              hasArrow: true,
              onTap: () => askHave(context, card),
            ),
            if (!isPoints && target.by != FeeCount.points && target.correction != 0)
              ListRow(
                icon: AppIcon.note,
                name: target.correction > 0 ? 'Added to match your number' : 'Taken off to match your number',
                detail: inWords(target.by, target.correction.abs()),
              ),
          ],
        ),
        if (!isPoints) ...[
          if (otherCards.isNotEmpty) _otherCards(store, fee, otherCards),
          ListCard(
            children: [
              CardHeading(fee.startsOn == null ? 'Purchases' : 'Since ${_withYear(fee.startsOn!)}'),
              for (final entry in year.purchases) _purchase(store, fee, entry),
              if (year.purchases.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Paragraph('Nothing on this card yet.', color: Look.of(context).quietInk),
                ),
            ],
          ),
        ],
      ],
    );
  }

  /// For a second card on the same card account.
  Widget _otherCards(MoneyStore store, CardFee fee, List<Account> cards) => ListCard(
    children: [
      const CardHeading('Do other cards count too?'),
      for (final card in cards)
        SwitchRow(
          icon: AppIcon.card,
          name: card.name,
          detail: fee.alsoCards.contains(card.name) ? 'Its purchases count too' : 'Doesn’t count',
          isOn: fee.alsoCards.contains(card.name),
          onChange: (isOn) =>
              store.change(store.now.withFee(cardName, fee.copyWith(alsoCards: _with(fee.alsoCards, card.name, isOn)))),
        ),
    ],
  );

  Widget _purchase(MoneyStore store, CardFee fee, Entry entry) {
    final counts = !fee.leftOut.contains(entry.id);
    return SwitchRow(
      icon: store.now.iconFor(entry),
      name: entry.shownName,
      detail: '${showTaka(entry.wholeAmount)}, ${entry.day.shortName}',
      isOn: counts,
      onChange: (isOn) => store.change(
        store.now.withFee(cardName, fee.copyWith(leftOut: _with(fee.leftOut, entry.id, !isOn))),
        notice: isOn ? 'Counted again' : 'Left out of the count',
      ),
    );
  }

  Set<String> _with(Set<String> all, String one, bool isIn) => isIn ? {...all, one} : ({...all}..remove(one));

  String _withYear(DateTime day) => '${day.longName} ${day.year}';
}
