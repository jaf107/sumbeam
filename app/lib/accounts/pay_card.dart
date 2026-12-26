import 'package:flutter/widgets.dart';

import '../entries/ask.dart';
import '../money/account.dart';
import '../money/changes.dart';
import '../money/money_store.dart';
import '../money/taka.dart';

/// Asks which account a card was paid from, then moves the money.
void askWhatPaid(BuildContext context, Account card) => askAccount(
  context,
  title: 'Paid from which account?',
  text: 'It counts as a transfer, not spending.',
  withCards: false,
  onChoose: (from) {
    final store = MoneyScope.read(context);
    final paid = card.toPay == 0 ? card.amount! : card.toPay;
    store.change(store.now.withCardPaid(card, from: from), notice: '${showTaka(paid)} moved from $from');
  },
);
