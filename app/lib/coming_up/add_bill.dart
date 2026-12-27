import 'package:flutter/widgets.dart';

import '../look/words.dart';
import '../money/days.dart';
import '../money/money_store.dart';
import '../money/monthly_bill.dart';
import '../money/plan_changes.dart';
import '../shared/ask_amount.dart';
import '../shared/open_page.dart';
import '../shared/pick_box.dart';
import '../shared/text_box.dart';
import '../shared/same_height.dart';
import '../shared/typing_page.dart';
import '../shared/when_sheet.dart';

/// Asks for a bill's name and day, then how much it is.
class AddBill extends StatefulWidget {
  const AddBill({super.key});

  @override
  State<AddBill> createState() => _AddBillState();
}

class _AddBillState extends State<AddBill> {
  final _name = TextEditingController();
  int _date = 1;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _askHowMuch() {
    final store = MoneyScope.read(context);
    final page = Navigator.of(context);
    final (name, date) = (_name.text.trim(), _date);
    openFullPage(
      context,
      AskAmount(
        title: '$name each month',
        help: (_) => 'Use a usual amount if it changes.',
        onSave: (amount) {
          // Counted from yesterday, so a bill for today is still to pay.
          final yesterday = store.now.today.plusDays(-1);
          store.change(
            store.now.withBill(MonthlyBill(name: name, amount: amount, date: date, doneUntil: yesterday)),
            notice: '$name added',
          );
          page.pop();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = _name.text.trim();
    final isTaken = MoneyScope.of(context).now.isPlanned(name);
    return TypingPage(
      saveName: 'Next, the amount',
      onSave: name.isEmpty || isTaken ? null : _askHowMuch,
      children: [
        Semantics(
          header: true,
          child: const ShrinkToFit(child: Words('Add a monthly bill', size: WordSize.title, heavy: true)),
        ),
        SteadyText(
          isTaken ? 'You already have one with this name.' : 'It shows under Coming up on Home.',
          others: const ['You already have one with this name.', 'It shows under Coming up on Home.'],
        ),
        TextBox(
          controller: _name,
          label: 'Name of the bill',
          hint: 'For example, Tuition fee',
          startsOpen: true,
          onChanged: () => setState(() {}),
        ),
        PickBox(
          label: 'Due on day',
          chosen: '$_date',
          onTap: () => askDateOfMonth(context, chosen: _date, onChoose: (date) => setState(() => _date = date)),
        ),
      ],
    );
  }
}
