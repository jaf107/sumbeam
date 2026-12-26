import 'package:flutter/widgets.dart';

import '../accounts/add_account.dart';
import '../accounts/edit_account.dart';
import '../look/icons.dart';
import '../money/account.dart';
import '../money/changes.dart';
import '../money/money_store.dart';
import '../money/taka.dart';
import '../shared/big_button.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';
import '../shared/switch_row.dart';
import 'setup_page.dart';

/// The accounts found in the emails, each with a switch. Without emails, the person adds them here.
class WhichAccountsPage extends StatefulWidget {
  const WhichAccountsPage({super.key, required this.onContinue, this.problem});

  final VoidCallback onContinue;

  /// What went wrong after the person pressed Continue.
  final String? problem;

  @override
  State<WhichAccountsPage> createState() => _WhichAccountsPageState();
}

class _WhichAccountsPageState extends State<WhichAccountsPage> {
  /// The marks of those that are switched off, since a name can change. They only leave when the person continues.
  final _notMine = <String>{};

  void _continue() {
    final store = MoneyScope.read(context);
    var next = store.now;
    for (final account in store.now.accounts) {
      if (_notMine.contains(account.mark)) next = next.withoutAccount(account.name, alsoItsEntries: true);
    }
    store.change(next);
    widget.onContinue();
  }

  @override
  Widget build(BuildContext context) {
    final accounts = MoneyScope.of(context).now.accounts;
    final wereFound = accounts.any((a) => a.isFromMessages);
    return SetupPage(
      part: 2,
      title: wereFound ? 'Which of these are yours?' : 'Add your accounts',
      text: wereFound
          ? 'Found in your emails, plus cash. Turn off any that belong to someone else, such as a parent’s card. '
                'Tap one to rename it, or to merge it if it’s here twice.'
          : 'Just a name for each one. Sumbeam never asks for account numbers, card numbers or bank passwords.',
      problem: widget.problem,
      buttons: [BigButton('Continue', onTap: _continue)],
      children: [
        ListCard(
          children: [
            for (final (i, account) in accounts.indexed)
              SwitchRow(
                icon: account.kind.icon,
                name: account.name,
                detail: _detail(account),
                isOn: !_notMine.contains(account.mark),
                hasLine: i > 0,
                onChange: (isMine) =>
                    setState(() => isMine ? _notMine.remove(account.mark) : _notMine.add(account.mark)),
                onOpen: () => openFullPage(context, EditAccount(account)),
              ),
            ListRow(
              icon: AppIcon.plus,
              name: wereFound ? 'Add one that’s missing' : 'Add a bank, card or wallet',
              hasLine: accounts.isNotEmpty,
              onTap: () => openFullPage(context, const AddAccount()),
            ),
          ],
        ),
      ],
    );
  }

  String _detail(Account account) =>
      [if (account.endingText.isNotEmpty) account.endingText, _amount(account)].join('. ');

  String _amount(Account account) {
    final amount = account.amount;
    if (!account.isFromMessages && account.endings.isNotEmpty) return 'No payments found';
    if (!account.isFromMessages) return account.kind == AccountKind.cash ? 'Count what you have now' : 'You added this';
    if (amount == null) return 'No amount in your emails';
    return account.isCard ? 'You owe ${showTaka(amount)}' : showTaka(amount);
  }
}
