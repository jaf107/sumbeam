import 'package:flutter/widgets.dart';

import '../money/found_monthly.dart';
import '../money/money_store.dart';
import '../money/monthly.dart';
import '../money/plan_changes.dart';
import '../money/taka.dart';
import '../shared/big_button.dart';
import '../shared/detail_page.dart';
import '../shared/small_parts.dart';
import '../shared/switch_row.dart';

/// After the salary day: which of the payments that repeat are monthly bills?
class FoundBillsPage extends StatefulWidget {
  const FoundBillsPage({super.key});

  @override
  State<FoundBillsPage> createState() => _FoundBillsPageState();
}

class _FoundBillsPageState extends State<FoundBillsPage> {
  /// As it was when the page opened, so a bill stays in sight after it is switched on.
  late final List<FoundBill> _found;

  @override
  void initState() {
    super.initState();
    _found = MoneyScope.read(context).now.foundBills;
  }

  @override
  Widget build(BuildContext context) {
    final store = MoneyScope.of(context);
    final money = store.now;
    return DetailPage(
      title: 'Which come every month?',
      subtitle: 'Found in your last 90 days. Card bills are added by themselves.',
      children: [
        ListCard(
          children: [
            for (final (i, found) in _found.indexed)
              SwitchRow(
                icon: found.bill.icon,
                name: found.name,
                detail: '${showTaka(found.amount)}, around the ${ordinal(found.date)}',
                isOn: money.bills.any((b) => b.name == found.name),
                hasLine: i > 0,
                onChange: (isOn) => store.change(isOn ? money.withBill(found.bill) : money.withoutBill(found.name)),
              ),
          ],
        ),
        BigButton('Done', onTap: () => Navigator.pop(context)),
      ],
    );
  }
}
