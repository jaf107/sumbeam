import 'package:flutter/widgets.dart';

import '../inbox/todo_card.dart';
import '../look/icons.dart';
import '../look/tone.dart';
import '../money/days.dart';
import '../money/found_monthly.dart';
import '../money/money_store.dart';
import '../money/monthly.dart';
import '../money/plan_changes.dart';
import '../money/taka.dart';
import '../shared/choice_sheet.dart';
import '../shared/small_parts.dart';

/// Asks whether payments that repeat are a monthly bill.
class FoundBillCard extends StatelessWidget {
  const FoundBillCard(this.found, {super.key});

  final FoundBill found;

  @override
  Widget build(BuildContext context) {
    final store = MoneyScope.read(context);
    final name = found.name;
    return TodoCard(
      icon: found.bill.icon,
      tone: Tone.spending,
      title: 'Is $name monthly?',
      detail: 'Around the ${ordinal(found.date)}, 3 months in a row',
      amount: '~${showTaka(found.amount)}',
      openLabel: 'See the payments',
      onOpen: () => showSheet(
        context,
        title: name,
        text: '3 payments that look like one monthly bill',
        content: (_) => Column(
          children: [
            for (final (i, payment) in found.payments.indexed)
              ListRow(
                icon: found.bill.icon,
                name: payment.day.longName,
                detail: payment.account,
                amount: showTaka(payment.amount),
                hasLine: i > 0,
              ),
          ],
        ),
      ),
      buttons: [
        TodoButton(
          'Yes, add it',
          icon: AppIcon.check,
          tone: Tone.moved,
          onTap: () => store.change(store.now.withBill(found.bill), notice: '$name added'),
        ),
        TodoButton(
          'No',
          icon: AppIcon.close,
          onTap: () => store.change(store.now.notMonthly(name), notice: 'Sumbeam won’t ask again'),
        ),
      ],
    );
  }
}
