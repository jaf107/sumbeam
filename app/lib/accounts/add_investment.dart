import 'package:flutter/widgets.dart';

import '../look/words.dart';
import '../money/changes.dart';
import '../money/coming_up.dart';
import '../money/investment.dart';
import '../money/money_store.dart';
import '../shared/ask_amount.dart';
import '../shared/open_page.dart';
import '../shared/segments.dart';
import '../shared/text_box.dart';
import '../shared/same_height.dart';
import '../shared/typing_page.dart';
import '../shared/when_sheet.dart';

/// Asks for a new investment's kind and name, then how much was put in.
class AddInvestment extends StatefulWidget {
  const AddInvestment({super.key});

  @override
  State<AddInvestment> createState() => _AddInvestmentState();
}

class _AddInvestmentState extends State<AddInvestment> {
  final _name = TextEditingController();
  InvestmentKind _kind = InvestmentKind.monthly;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _askHowMuch() {
    final store = MoneyScope.read(context);
    final page = Navigator.of(context);
    final (name, kind) = (_name.text.trim(), _kind);
    void add(Investment one) {
      store.change(store.now.withInvestment(one), notice: '$name added');
      page.pop();
    }

    final isFund = kind == InvestmentKind.providentFund;
    openFullPage(
      context,
      AskAmount(
        title: 'You put in, so far',
        help: (_) => isFund ? 'From your last statement.' : 'Everything you’ve paid into it. Profit goes in later.',
        onSave: (putIn) {
          final one = Investment(name: name, kind: kind, putIn: putIn);
          if (!isFund) return add(one);
          // The months after the statement are added by the app, so none is counted twice.
          askPastMonth(
            context,
            title: 'As of which month?',
            text: 'The month of that statement.',
            today: store.now.today,
            onChoose: (month) => askFundMonthly(
              context,
              one,
              onChoose: (monthly, day) => add(one.withStatement(putIn, month, monthly: monthly, day: day)),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = _name.text.trim();
    final isTaken = MoneyScope.of(context).now.investments.any((i) => i.name.toLowerCase() == name.toLowerCase());
    return TypingPage(
      saveName: 'Next, the amount',
      onSave: name.isEmpty || isTaken ? null : _askHowMuch,
      children: [
        Semantics(
          header: true,
          child: const ShrinkToFit(child: Words('Add an investment', size: WordSize.title, heavy: true)),
        ),
        SteadyText(
          isTaken ? 'You already have an investment with this name.' : _kind.help,
          others: [
            'You already have an investment with this name.',
            for (final kind in InvestmentKind.values) kind.help,
          ],
        ),
        Segments(
          options: [for (final kind in InvestmentKind.values) Segment(kind, kind.name)],
          current: _kind,
          onChoose: (kind) => setState(() {
            _kind = kind;
            // Never over what the person typed.
            if (kind == InvestmentKind.providentFund && _name.text.trim().isEmpty) _name.text = 'Provident fund';
          }),
        ),
        TextBox(
          controller: _name,
          label: 'Name of the investment',
          hint: 'Give it a name',
          startsOpen: true,
          onChanged: () => setState(() {}),
        ),
      ],
    );
  }
}

/// What goes into a provident fund each month. The day is asked only when no salary is tracked: with one, each salary
/// that arrives adds it.
void askFundMonthly(BuildContext context, Investment one, {required void Function(int monthly, int? day) onChoose}) {
  final money = MoneyScope.read(context).now;
  openFullPage(
    context,
    AskAmount(
      title: '${one.name} each month',
      help: (_) => 'Your share plus your employer’s.',
      start: one.monthly,
      onSave: (monthly) => money.salary != null
          ? onChoose(monthly, null)
          : askDateOfMonth(context, chosen: one.monthlyDay, onChoose: (day) => onChoose(monthly, day)),
    ),
  );
}
