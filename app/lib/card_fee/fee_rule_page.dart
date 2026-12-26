import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/card_fee.dart';
import '../money/days.dart';
import '../money/fee_year.dart';
import '../money/money_store.dart';
import '../money/taka.dart';
import '../shared/big_button.dart';
import '../shared/detail_page.dart';
import '../shared/segments.dart';
import '../shared/small_parts.dart';
import 'ask_fee.dart';

/// The person's own rule for one card's yearly fee. Every part of it can be changed.
class FeeRulePage extends StatelessWidget {
  const FeeRulePage(this.cardName, {super.key});

  final String cardName;

  @override
  Widget build(BuildContext context) {
    final store = MoneyScope.of(context);
    final card = store.now.accountCalled(cardName);
    final year = card == null ? null : store.now.feeYearOf(card);
    if (card == null || year == null || year.fee.hasNoFee) {
      return DetailPage(title: 'Fee rule', subtitle: 'No rule for $cardName.');
    }
    final fee = year.fee;
    final (target, second, end) = (fee.target!, fee.second, fee.endsOn);
    return DetailPage(
      title: 'Fee rule',
      subtitle: cardName,
      children: [
        ListCard(
          children: [
            _row(AppIcon.check, 'How it’s waived', target.by.name, () => askHowWaived(context, card), hasLine: false),
            _row(AppIcon.chart, 'Target', '${_needed(target)} a year', () => askNeeded(context, card)),
            _row(
              AppIcon.list,
              'So far',
              fee.isUnsure ? 'Not sure' : inWords(target.by, year.have(target)),
              () => askHave(context, card),
            ),
            _row(
              AppIcon.calendar,
              'Fee is charged',
              end == null ? 'Not sure' : 'Around ${end.longName}',
              () => askFeeMonth(context, card),
            ),
            _row(
              AppIcon.bill,
              'The fee',
              fee.fee == null ? 'Not added' : '${showTaka(fee.fee!)} a year',
              () => askFee(context, card),
            ),
            _row(
              AppIcon.plus,
              'Second way',
              second == null ? 'Add one if your bank gives a choice' : '${_needed(second)}. Either one is enough.',
              () => askSecondWay(context, card),
            ),
          ],
        ),
        ListCard(
          children: [
            const CardHeading('Do you have to ask the bank?'),
            Segments<bool?>(
              current: fee.mustAsk,
              onChoose: (mustAsk) => store.change(store.now.withFee(cardName, fee.copyWith(mustAsk: (mustAsk,)))),
              options: const [Segment(true, 'Yes'), Segment(false, 'No'), Segment(null, 'Not sure')],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Paragraph(
                'This is your own rule. If your bank’s page changes, Sumbeam leaves it alone.',
                color: Look.of(context).quietInk,
              ),
            ),
          ],
        ),
        BigButton(
          'Stop tracking this fee',
          isMain: false,
          onTap: () {
            store.change(store.now.withFee(cardName, null), notice: 'Fee no longer tracked');
            Navigator.pop(context);
          },
        ),
      ],
    );
  }

  String _needed(FeeTarget target) =>
      target.by == FeeCount.spending ? showTaka(target.needed) : inWords(target.by, target.needed);

  Widget _row(AppIcon icon, String name, String detail, VoidCallback onTap, {bool hasLine = true}) =>
      ListRow(icon: icon, name: name, detail: detail, hasLine: hasLine, hasArrow: true, onTap: onTap);
}
