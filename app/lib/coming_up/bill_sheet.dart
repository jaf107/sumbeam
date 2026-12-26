import 'package:flutter/widgets.dart';

import '../money/days.dart';
import '../money/money_store.dart';
import '../money/monthly_bill.dart';
import '../money/plan_changes.dart';
import '../money/taka.dart';
import '../shared/ask_amount.dart';
import '../shared/choice_sheet.dart';
import '../shared/open_page.dart';

/// What the person can do with one monthly bill.
void showBill(BuildContext context, MonthlyBill bill) {
  final store = MoneyScope.read(context);
  final today = store.now.today;
  final isDone = bill.isDone(today);
  final day = isDone ? bill.doneUntil : bill.nextOn;
  void change(MonthlyBill next, String notice) => store.change(store.now.withBill(next), notice: notice);

  showQuestion(
    context,
    title: bill.name,
    text: '${showTaka(bill.amount)}, ${bill.daysLate(today) > 0 ? 'was due' : 'next'} on ${day.longName}',
    firstIsMain: true,
    answers: [
      if (isDone)
        ('Count it this month', () => change(bill.notDone(), '${bill.name} counts again'))
      else ...[
        ('Already paid', () => change(bill.done('Already paid'), '${bill.name} is paid')),
        ('Skip it this month', () => change(bill.done('Skipped'), '${bill.name} is skipped this time')),
      ],
      (
        'Change the amount',
        () => openFullPage(
          context,
          AskAmount(
            title: '${bill.name} each month',
            help: (_) => 'Use a usual amount if it changes.',
            start: bill.amount,
            onSave: (amount) => change(bill.withAmount(amount), 'Amount changed'),
          ),
        ),
      ),
      (
        'It isn’t monthly any more',
        () => store.change(store.now.withoutBill(bill.name), notice: '${bill.name} removed'),
      ),
    ],
  );
}
