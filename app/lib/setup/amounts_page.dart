import 'package:flutter/widgets.dart';

import '../accounts/add_account.dart';
import '../look/icons.dart';
import '../money/account.dart';
import '../money/changes.dart';
import '../money/money_store.dart';
import '../money/taka.dart';
import '../shared/ask_amount.dart';
import '../shared/big_button.dart';
import '../shared/open_page.dart';
import '../shared/slide_to_remove.dart';
import '../shared/small_parts.dart';
import 'setup_page.dart';

/// What is in each account today, and what is owed on each card.
class AmountsPage extends StatelessWidget {
  const AmountsPage({super.key, required this.onContinue});

  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final accounts = MoneyScope.of(context).now.accounts;
    final own = [...accounts.where((a) => !a.isCard)];
    final cards = [...accounts.where((a) => a.isCard)];
    return SetupPage(
      part: 2,
      title: 'Check your starting amounts',
      text: 'Tap one to change it. Slide it left to remove it.',
      buttons: [BigButton('Continue', onTap: onContinue)],
      children: [
        if (own.isNotEmpty) _card(context, 'You have', own),
        if (cards.isNotEmpty) _card(context, 'You owe on cards', cards),
        ListCard(
          children: [
            ListRow(
              icon: AppIcon.plus,
              name: 'Add another account',
              detail: 'You can also do this later',
              hasLine: false,
              onTap: () => openFullPage(context, const AddAccount()),
            ),
          ],
        ),
      ],
    );
  }

  Widget _card(BuildContext context, String name, List<Account> accounts) => ListCard(
    children: [
      CardHeading(name),
      for (final account in accounts)
        SlideToRemove(
          key: ValueKey(account.name),
          label: 'Remove ${account.name}',
          onRemove: () {
            final store = MoneyScope.read(context);
            store.change(
              store.now.withoutAccount(account.name, alsoItsEntries: true),
              notice: '${account.name} removed',
            );
          },
          child: ListRow(
            icon: account.kind.icon,
            name: account.name,
            detail: account.amount == null ? 'Left out until you add it' : _from(account),
            needsAnswer: account.amount == null,
            amount: account.amount == null ? 'Add' : showTaka(account.amount!),
            hasArrow: true,
            onTap: () => _ask(context, account),
          ),
        ),
    ],
  );

  String _from(Account account) => switch (account.updatedBy) {
    UpdatedBy.email => account.wasCorrected ? 'You entered this today' : 'From your latest email',
    UpdatedBy.sms => 'From your latest SMS',
    UpdatedBy.you => 'You entered this today',
  };

  void _ask(BuildContext context, Account account) {
    final store = MoneyScope.read(context);
    openFullPage(
      context,
      AskAmount(
        title: switch (account.kind) {
          AccountKind.card => '${account.name}, what you owe now',
          AccountKind.cash => 'Cash you have now',
          _ => '${account.name} balance now',
        },
        start: account.amount,
        mayBeZero: true,
        help: (_) => switch (account.kind) {
          AccountKind.card => 'Not your limit, only what you’ve spent and not paid',
          AccountKind.cash => 'A rough count is fine',
          _ => 'You can correct it any time',
        },
        onSave: (amount) => store.change(store.now.withAmount(account.name, amount)),
      ),
    );
  }
}
