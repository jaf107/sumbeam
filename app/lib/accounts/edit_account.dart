import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/account.dart';
import '../money/changes.dart';
import '../money/money_store.dart';
import '../shared/account_icon.dart';
import '../shared/choice_sheet.dart';
import '../shared/segments.dart';
import '../shared/small_parts.dart';
import '../shared/text_box.dart';
import '../shared/typing_page.dart';

/// Changes an account's name or kind, or merges it into another one when the same account is there twice.
class EditAccount extends StatefulWidget {
  const EditAccount(this.account, {super.key});

  final Account account;

  @override
  State<EditAccount> createState() => _EditAccountState();
}

class _EditAccountState extends State<EditAccount> {
  late final _name = TextEditingController(text: widget.account.name);
  late AccountKind _kind = widget.account.kind;

  Account get _account => widget.account;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final store = MoneyScope.read(context);
    final name = _name.text.trim();
    if (name != _account.name || _kind != _account.kind) {
      store.change(
        store.now.withEdited(_account, name: name, kind: _kind),
        notice: '$name saved',
      );
    }
    Navigator.pop(context);
  }

  void _askToMerge(List<Account> others) => showSheet(
    context,
    title: 'Merge ${_account.name} into which one?',
    text: 'All its entries move there. The one you pick keeps its name and kind.',
    content: (sheet) => ListCard(
      children: [
        for (final (i, other) in others.indexed)
          ListRow(
            picture: AccountIcon(other),
            name: other.name,
            detail: other.endingText.isEmpty ? other.kind.name : other.endingText,
            hasLine: i > 0,
            onTap: () {
              Navigator.pop(sheet);
              _merge(other);
            },
          ),
      ],
    ),
  );

  void _merge(Account into) {
    final store = MoneyScope.read(context);
    store.change(store.now.withMerged(_account, into: into), notice: '${_account.name} is now part of ${into.name}');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final name = _name.text.trim();
    final accounts = MoneyScope.of(context).now.accounts;
    final isTaken = accounts.any((a) => a.name != _account.name && a.name.toLowerCase() == name.toLowerCase());
    // Cash is in no message, so it is never there twice.
    final others = [
      if (_account.kind != AccountKind.cash)
        for (final other in accounts)
          if (other.name != _account.name && other.kind != AccountKind.cash) other,
    ];
    final hasFlipped = _account.isCard != (_kind == AccountKind.card);
    return TypingPage(
      saveName: 'Save',
      onSave: name.isEmpty || isTaken ? null : _save,
      children: [
        Semantics(
          header: true,
          child: const ShrinkToFit(child: Words('Edit this account', size: WordSize.title, heavy: true)),
        ),
        if (isTaken || _account.endingText.isNotEmpty)
          Paragraph(
            isTaken ? 'You already have an account with this name.' : '${_account.endingText} in your messages.',
            color: look.quietInk,
          ),
        TextBox(
          controller: _name,
          label: 'Name of the account',
          hint: 'For example, City Bank savings',
          onChanged: () => setState(() {}),
        ),
        Segments(
          options: [for (final kind in AccountKind.values) Segment(kind, kind.name)],
          current: _kind,
          onChoose: (kind) => setState(() => _kind = kind),
        ),
        Paragraph(
          _kind == AccountKind.card
              ? 'Only for a credit card, where you owe what you spend. A debit card spends from your bank account, so '
                    'choose Bank for it.'
              : 'Money in it counts as yours.',
          color: look.quietInk,
        ),
        if (hasFlipped && _account.amount != null)
          Paragraph('You’ll need to check its amount again after this.', color: look.quietInk),
        if (others.isNotEmpty)
          ListCard(
            children: [
              ListRow(
                icon: AppIcon.swap,
                name: 'Merge into another account',
                detail: 'If this one is in your list twice',
                hasLine: false,
                hasArrow: true,
                onTap: () => _askToMerge(others),
              ),
            ],
          ),
      ],
    );
  }
}
