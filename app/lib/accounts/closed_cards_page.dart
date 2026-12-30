import 'package:flutter/widgets.dart';

import '../money/days.dart';
import '../money/money_store.dart';
import '../shared/account_icon.dart';
import '../shared/detail_page.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';
import 'account_page.dart';

/// Cards the person closed that owe nothing (CC23). One that owes stays in "You owe".
class ClosedCardsPage extends StatelessWidget {
  const ClosedCardsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final money = MoneyScope.of(context).now;
    final cards = [...money.accounts.where((a) => a.isCard && a.isDone)];
    return DetailPage(
      title: 'Closed cards',
      children: [
        ListCard(
          children: [
            for (final (i, card) in cards.indexed)
              ListRow(
                picture: AccountIcon(card),
                name: card.name,
                detail: 'Closed ${card.closedOn!.longName}',
                hasLine: i > 0,
                hasArrow: true,
                onTap: () => openPage(context, AccountPage(card.name)),
              ),
          ],
        ),
      ],
    );
  }
}
