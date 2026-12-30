import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../money/account.dart';
import '../money/changes.dart';
import '../money/monthly.dart';
import '../money/days.dart';
import '../money/money_store.dart';
import '../money/taka.dart';
import '../shared/ask_amount.dart';
import '../shared/big_button.dart';
import '../shared/choice_sheet.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';
import '../shared/when_sheet.dart';
import 'bill_password.dart';

/// On the card's page while this month's bill can't be read.
class LockedBillCard extends StatelessWidget {
  const LockedBillCard(this.card, {super.key});

  final Account card;

  @override
  Widget build(BuildContext context) => ListCard(
    children: [
      const CardHeading('This month’s bill'),
      ListRow(
        icon: AppIcon.lock,
        name: 'It arrived locked',
        detail: 'Your last four digits didn’t open the file',
        hasArrow: true,
        onTap: () => showWhyLocked(context, card),
      ),
      ListRow(
        icon: AppIcon.lock,
        name: 'Type its password',
        detail: 'It’s in your bank’s email',
        needsAnswer: true,
        hasArrow: true,
        onTap: () => askBillPassword(context, card),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: BigButton('Type the amount', onTap: () => askForBill(context, card)),
      ),
    ],
  );
}

/// What Sumbeam tried, and what it never asks for.
void showWhyLocked(BuildContext context, Account card) => showSheet(
  context,
  title: 'Your ${card.name} bill is locked',
  text: 'This is what Sumbeam saw.',
  content: (sheet) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ListRow(
        icon: AppIcon.mail,
        name: 'Email from your bank',
        detail: 'Your card statement, with a locked file',
        amount: card.lockedBillOn?.shortName ?? '',
        hasLine: false,
      ),
      const ListRow(icon: AppIcon.lock, name: 'Your card’s last four digits', detail: 'They didn’t open it'),
      const ListRow(icon: AppIcon.card, name: 'Never needed', detail: 'Your full card number or PIN'),
      const SizedBox(height: 14),
      BigButton('Close', isMain: false, onTap: () => Navigator.pop(sheet)),
    ],
  ),
);

/// The amount, then the day it is due.
void askForBill(BuildContext context, Account card) {
  final store = MoneyScope.read(context);
  openFullPage(
    context,
    AskAmount(
      title: '${card.name} bill, the full amount due',
      help: (_) => 'Open the bill in your email and copy the total. Sumbeam never asks for your card number.',
      start: card.bill?.amount,
      onSave: (amount) => askDateOfMonth(
        context,
        title: 'When is it due?',
        text: '${showTaka(amount)}, on which day of the month?',
        chosen: card.bill?.dueOn.day,
        onChoose: (date) => store.change(
          store.now.withTypedBill(card.name, amount, nextMonthly(date, after: store.now.today.plusDays(-1))),
          notice: 'Bill saved',
        ),
      ),
    ),
  );
}
