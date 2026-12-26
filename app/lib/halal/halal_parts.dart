import 'package:flutter/widgets.dart';

import '../entries/entry_page.dart';
import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/account.dart';
import '../money/days.dart';
import '../money/halal.dart';
import '../money/money_store.dart';
import '../money/taka.dart';
import '../shared/big_button.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';
import '../shared/switch_row.dart';
import 'give_away_page.dart';

/// On Accounts while interest is left. Its edge has the colour of things that wait for the person.
class GiveAwayCard extends StatelessWidget {
  const GiveAwayCard({super.key});

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(look.corner),
        border: Border.all(color: look.alert, width: 3, strokeAlign: BorderSide.strokeAlignOutside),
      ),
      child: ListCard(
        children: [
          CardHeading(
            'Interest to give away',
            badges: [Badge(showTaka(MoneyScope.of(context).now.leftToGive), Fill(look.alert, look.alertText))],
          ),
          const Paragraph('This is in your total, but it isn’t your income. Give it away, then mark it here.'),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: ButtonPair(
              BigButton('I gave it away', onTap: () => askWhereGivenFrom(context)),
              BigButton('See where from', isMain: false, onTap: () => openPage(context, const GiveAwayPage())),
            ),
          ),
        ],
      ),
    );
  }
}

/// Says that an account or card is Islamic, so what the bank adds or charges isn't called interest.
class IslamicSwitch extends StatelessWidget {
  const IslamicSwitch(this.account, {super.key, this.name});

  final Account account;

  /// "This is an Islamic account" when left out.
  final String? name;

  @override
  Widget build(BuildContext context) {
    final isOn = account.isIslamic;
    final (detail, notice) = switch ((account.isCard, isOn)) {
      (true, true) => ('Fees aren’t called interest', 'Interest is flagged again'),
      (true, false) => ('Interest and late fees are flagged', 'Marked as an Islamic card'),
      (false, true) => ('Its profit counts as income', 'Interest is kept apart again'),
      (false, false) => ('Interest is kept out of income', 'Profit now counts as income'),
    };
    return SwitchRow(
      icon: account.kind.icon,
      name: name ?? 'This is an Islamic ${account.isCard ? 'card' : 'account'}',
      detail: detail,
      isOn: isOn,
      onChange: (isIslamic) {
        final store = MoneyScope.read(context);
        store.change(store.now.withIslamic(account.name, isIslamic), notice: notice);
      },
    );
  }
}

/// What a card charged this month, and how to keep it from charging more.
class CardInterest extends StatelessWidget {
  const CardInterest(this.card, {super.key});

  final Account card;

  @override
  Widget build(BuildContext context) {
    final paid = MoneyScope.of(context).now.interestPaidOn(card.name);
    final sum = paid.fold(0, (sum, e) => sum + e.amount);
    final (toPay, dueOn) = (card.toPay, card.bill?.dueOn);
    final toDo = card.lockedBillOn != null
        ? 'Type this month’s bill first'
        : toPay == 0
        ? 'Nothing to pay right now'
        : dueOn == null
        ? 'This month’s bill isn’t here yet'
        : 'Pay ${showTaka(toPay)} by ${dueOn.longName} ${sum > 0 ? 'to stop more' : 'to keep it that way'}';
    return ListCard(
      children: [
        const CardHeading('Interest and late fees'),
        if (card.isIslamic)
          const ListRow(icon: AppIcon.check, name: 'Islamic card', detail: 'Its fees are service fees, not interest')
        else if (sum > 0)
          ListRow(
            icon: AppIcon.bill,
            name: '${showTaka(sum)} interest this month',
            detail: toDo,
            needsAnswer: true,
            hasArrow: true,
            onTap: () => openPage(context, EntryPage(paid.first.id)),
          )
        else
          ListRow(icon: AppIcon.check, name: 'None this month', detail: toDo),
      ],
    );
  }
}
