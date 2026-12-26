import 'package:flutter/widgets.dart';

import '../look/look.dart';
import '../look/words.dart';
import '../money/changes.dart';
import '../money/days.dart';
import '../money/entry.dart';
import '../money/money_store.dart';
import '../money/taka.dart';
import '../shared/day_sheet.dart';
import '../shared/number_keys.dart';
import '../shared/pick_box.dart';
import '../shared/room.dart';
import '../shared/segments.dart';
import '../shared/small_parts.dart';
import '../shared/text_box.dart';
import '../shared/typing_page.dart';
import 'ask.dart';
import 'new_entry.dart';

/// For cash, and anything else that no message tells about.
class AddEntry extends StatefulWidget {
  const AddEntry({super.key});

  @override
  State<AddEntry> createState() => _AddEntryState();
}

class _AddEntryState extends State<AddEntry> {
  final _name = TextEditingController();
  late NewEntry _entry = NewEntry.startingWith(MoneyScope.read(context).now);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _change(NewEntry entry) => setState(() => _entry = entry);

  /// A shop the person sorted before keeps its category.
  void _onName() {
    final learned = MoneyScope.read(context).now.learned[_name.text.trim()];
    _change(_entry.copyWith(name: _name.text, category: learned));
  }

  void _save() {
    final store = MoneyScope.read(context);
    store.change(store.now.withEntry(_entry.toEntry(store.now.newId)), notice: _entry.notice);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final money = MoneyScope.of(context).now;
    final (help, isWarning) = _entry.help(money);
    // The phone's own keyboard needs the room while words are typed.
    final isTypingWords = MediaQuery.viewInsetsOf(context).bottom > 0 && !RoomScope.hasNumberKeys(context);
    return NumberKeyboard(
      onChanged: (amount) => _change(_entry.withAmount(amount)),
      onDone: _entry.isReady && _entry.twinIn(money) == null ? _save : null,
      builder: (keys) => TypingPage(
        saveName: _entry.twinIn(money) == null ? 'Save' : 'Add it anyway',
        onSave: _entry.isReady ? _save : null,
        bottom: isTypingWords ? null : keys,
        children: [
          Segments(
            current: _entry.kind,
            onChoose: (kind) => _change(_entry.copyWith(kind: kind)),
            options: const [
              Segment(EntryKind.spent, 'Spent'),
              Segment(EntryKind.income, 'Received'),
              Segment(EntryKind.moved, 'Moved'),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Words(switch (_entry.kind) {
                  EntryKind.spent => 'You spent',
                  EntryKind.income => 'You received',
                  EntryKind.moved => 'You moved',
                }, color: look.quietInk),
              ),
              Semantics(
                liveRegion: true,
                child: ShrinkToFit(child: Words(showTaka(_entry.amount ?? 0), size: WordSize.huge, heavy: true)),
              ),
              ConstrainedBox(
                // Room for two lines, so nothing jumps while typing.
                constraints: const BoxConstraints(minHeight: 42),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 8,
                  children: [
                    if (isWarning) const Padding(padding: EdgeInsets.only(top: 7), child: AlertDot()),
                    Expanded(child: Paragraph(help, color: look.quietInk)),
                  ],
                ),
              ),
            ],
          ),
          PickBoxes(_boxes(money.today)),
          TextBox(controller: _name, label: _nameHint, hint: _nameHint, onChanged: _onName),
        ],
      ),
    );
  }

  String get _nameHint => switch (_entry.kind) {
    EntryKind.spent => 'Where? You can leave this empty',
    EntryKind.income => 'Who from? You can leave this empty',
    EntryKind.moved => 'Name, if you want one',
  };

  List<PickBox> _boxes(DateTime today) {
    final day = PickBox(
      label: 'Date',
      chosen: _entry.day == today ? 'Today' : _entry.day.shortName,
      onTap: () => showDays(
        context,
        today: today,
        chosen: _entry.day,
        onChoose: (day) => _change(_entry.copyWith(day: day)),
      ),
    );
    final account = PickBox(
      label: _entry.kind == EntryKind.moved ? 'From' : 'Account',
      chosen: _entry.account ?? 'None yet',
      onTap: () => askAccount(
        context,
        chosen: _entry.account,
        onChoose: (name) => _change(_entry.withAccounts(from: name)),
      ),
    );
    return switch (_entry.kind) {
      EntryKind.spent => [
        PickBox(
          label: 'Category',
          chosen: _entry.category,
          onTap: () => askCategory(
            context,
            chosen: _entry.category,
            onChoose: (category) => _change(_entry.copyWith(category: category)),
          ),
        ),
        account,
        day,
      ],
      EntryKind.income => [
        PickBox(
          label: 'Kind',
          chosen: _entry.incomeKind,
          onTap: () => askIncomeKind(
            context,
            chosen: _entry.incomeKind,
            onChoose: (kind) => _change(_entry.copyWith(incomeKind: kind)),
          ),
        ),
        account,
        day,
      ],
      EntryKind.moved => [
        account,
        PickBox(
          label: 'To',
          chosen: _entry.toAccount ?? 'None yet',
          onTap: () => askAccount(
            context,
            title: 'To which account?',
            chosen: _entry.toAccount,
            onChoose: (name) => _change(_entry.withAccounts(to: name)),
          ),
        ),
        day,
      ],
    };
  }
}
