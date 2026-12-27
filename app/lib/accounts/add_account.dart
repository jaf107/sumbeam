import 'package:flutter/widgets.dart';

import '../look/words.dart';
import '../money/account.dart';
import '../money/changes.dart';
import '../money/money_store.dart';
import '../shared/segments.dart';
import '../shared/text_box.dart';
import '../shared/same_height.dart';
import '../shared/typing_page.dart';

/// Asks for a new account's kind and name. Its amount is asked for on its own page.
class AddAccount extends StatefulWidget {
  const AddAccount({super.key});

  @override
  State<AddAccount> createState() => _AddAccountState();
}

class _AddAccountState extends State<AddAccount> {
  final _name = TextEditingController();
  AccountKind _kind = AccountKind.bank;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final store = MoneyScope.read(context);
    final name = _name.text.trim();
    store.change(
      store.now.withAccount(Account(name: name, kind: _kind, amount: null)),
      notice: '$name added',
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final name = _name.text.trim();
    final isTaken = MoneyScope.of(context).now.accounts.any((a) => a.name.toLowerCase() == name.toLowerCase());
    return TypingPage(
      saveName: 'Add',
      onSave: name.isEmpty || isTaken ? null : _save,
      children: [
        Semantics(
          header: true,
          child: const ShrinkToFit(child: Words('Add an account', size: WordSize.title, heavy: true)),
        ),
        SteadyText(
          isTaken ? 'You already have an account with this name.' : 'Just a name. Leave out account and card numbers.',
          others: const [
            'You already have an account with this name.',
            'Just a name. Leave out account and card numbers.',
          ],
        ),
        Segments(
          options: [for (final kind in AccountKind.values) Segment(kind, kind.name)],
          current: _kind,
          onChoose: (kind) => setState(() => _kind = kind),
        ),
        TextBox(
          controller: _name,
          label: 'Name of the account',
          hint: 'For example, City Bank savings',
          startsOpen: true,
          onChanged: () => setState(() {}),
        ),
      ],
    );
  }
}
