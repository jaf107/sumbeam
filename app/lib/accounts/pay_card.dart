import 'package:flutter/widgets.dart';

import '../money/account.dart';
import '../money/changes.dart';
import '../money/money_store.dart';
import '../money/taka.dart';
import '../shared/choice_sheet.dart';

/// Asks which account a card was paid from, then moves the money.
void askWhatPaid(BuildContext context, Account card) {
  final store = MoneyScope.read(context);
  showChoices(
    context,
    title: 'Paid from which account?',
    text: 'It counts as a transfer, not spending.',
    choices: [
      for (final account in store.now.accounts.where((a) => !a.isCard))
        SheetChoice(
          name: account.name,
          icon: account.kind.icon,
          onTap: () {
            final paid = card.toPay == 0 ? card.amount! : card.toPay;
            store.change(
              store.now.withCardPaid(card, from: account.name),
              notice: '${showTaka(paid)} moved from ${account.name}',
            );
          },
        ),
    ],
  );
}
