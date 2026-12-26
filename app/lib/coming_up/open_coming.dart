import 'package:flutter/widgets.dart';

import '../accounts/account_page.dart';
import '../accounts/investment_page.dart';
import '../look/look.dart';
import '../money/coming_up.dart';
import '../money/days.dart';
import '../money/money_store.dart';
import '../money/taka.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';
import 'bill_sheet.dart';
import 'expected_page.dart';

/// One line of money still to come. Home and Coming up both show it.
class ComingRow extends StatelessWidget {
  const ComingRow(this.coming, {super.key, required this.detail, this.hasLine = true});

  final ComingUp coming;
  final String detail;
  final bool hasLine;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final isIncome = coming.kind == ComingKind.income;
    return ListRow(
      icon: coming.icon,
      name: coming.name,
      detail: detail,
      needsAnswer: coming.daysLate > 0,
      amount: showChange(isIncome ? coming.amount : -coming.amount),
      amountColor: switch (coming.kind) {
        ComingKind.income => look.incomeText,
        ComingKind.bill || ComingKind.cardBill => look.spendingText,
        // Money put aside is still the person's own, so it isn't red.
        ComingKind.investing => look.ink,
      },
      hasLine: hasLine,
      onTap: () => _open(context),
    );
  }

  void _open(BuildContext context) {
    switch (coming.kind) {
      case ComingKind.cardBill:
        openPage(context, AccountPage(coming.of));
      case ComingKind.investing:
        openPage(context, InvestmentPage(coming.of));
      case ComingKind.income:
        openPage(context, ExpectedPage(coming.of));
      case ComingKind.bill:
        final bill = MoneyScope.read(context).now.bills.firstWhere((b) => b.name == coming.of);
        showBill(context, bill);
    }
  }
}

/// "3 days late, due 1 January", or "1 January, every month".
String goingOutDetail(ComingUp coming) {
  final date = coming.day.longName;
  if (coming.late case final late?) return '$late, due $date';
  return switch (coming.kind) {
    ComingKind.bill => '$date, every month',
    ComingKind.investing => '$date, into your investment',
    _ => date,
  };
}
