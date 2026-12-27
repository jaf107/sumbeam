import 'package:flutter/widgets.dart';

import '../entries/ask.dart';
import '../look/words.dart';
import '../money/expected.dart';
import '../money/money_store.dart';
import '../money/plan_changes.dart';
import '../shared/ask_amount.dart';
import '../shared/open_page.dart';
import '../shared/pick_box.dart';
import '../shared/segments.dart';
import '../shared/text_box.dart';
import '../shared/same_height.dart';
import '../shared/typing_page.dart';
import '../shared/when_sheet.dart';

/// Asks who the money is from, when it should come and where it goes. Then how much.
class AddExpected extends StatefulWidget {
  const AddExpected({super.key});

  @override
  State<AddExpected> createState() => _AddExpectedState();
}

class _AddExpectedState extends State<AddExpected> {
  final _name = TextEditingController();
  bool _everyMonth = false;
  When? _when;
  late String _into;

  @override
  void initState() {
    super.initState();
    _into = MoneyScope.read(context).now.mainAccount;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _askHowMuch() {
    final store = MoneyScope.read(context);
    final page = Navigator.of(context);
    final one = Expected(
      name: _name.text.trim(),
      when: _when,
      everyMonth: _everyMonth,
      date: _when?.day.day,
      into: _into,
    );
    void save(int? amount) {
      store.change(store.now.withExpected(one.withAmount(amount)), notice: '${one.name} added to Coming up');
      page.pop();
    }

    openFullPage(
      context,
      AskAmount(
        title: 'How much do you expect?',
        help: (_) => 'A rough amount is fine.',
        onUnsure: () => save(null),
        onSave: save,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final money = MoneyScope.of(context).now;
    final name = _name.text.trim();
    // The salary has a page of its own.
    final isTaken = name.toLowerCase() == Expected.salary.toLowerCase() || money.isPlanned(name);
    return TypingPage(
      saveName: 'Next, the amount',
      onSave: name.isEmpty || isTaken ? null : _askHowMuch,
      children: [
        Semantics(
          header: true,
          child: const ShrinkToFit(child: Words('Add money you expect', size: WordSize.title, heavy: true)),
        ),
        SteadyText(
          isTaken ? 'You already have one with this name.' : 'It stays out of your total until it arrives.',
          others: const ['You already have one with this name.', 'It stays out of your total until it arrives.'],
        ),
        Segments(
          options: const [Segment(false, 'Once'), Segment(true, 'Every month')],
          current: _everyMonth,
          onChoose: (everyMonth) => setState(() => _everyMonth = everyMonth),
        ),
        TextBox(
          controller: _name,
          label: 'Who or what it is from',
          hint: 'Who or what is it from?',
          startsOpen: true,
          onChanged: () => setState(() {}),
        ),
        PickBoxes([
          PickBox(
            label: 'When',
            chosen: _when?.name(money.today) ?? 'Not sure',
            onTap: () => askWhen(context, today: money.today, onChoose: (chosen) => setState(() => _when = chosen)),
          ),
          PickBox(
            label: 'Into',
            chosen: _into,
            onTap: () =>
                askAccount(context, chosen: _into, withCards: false, onChoose: (into) => setState(() => _into = into)),
          ),
        ]),
      ],
    );
  }
}
