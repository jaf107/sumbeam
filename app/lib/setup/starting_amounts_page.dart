import 'package:flutter/widgets.dart';

import '../accounts/edit_account.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/account.dart';
import '../money/money_store.dart';
import '../money/question.dart';
import '../money/setup_left.dart';
import '../shared/account_icon.dart';
import '../shared/big_button.dart';
import '../shared/detail_page.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';
import '../shared/taka_box.dart';
import '../shared/tap_area.dart';

/// Every account without an amount, each with a box to type it in. Some can wait for another day.
class StartingAmountsPage extends StatefulWidget {
  const StartingAmountsPage({super.key});

  @override
  State<StartingAmountsPage> createState() => _StartingAmountsPageState();
}

class _StartingAmountsPageState extends State<StartingAmountsPage> {
  /// What is typed, by the account's name.
  final _typed = <String, TextEditingController>{};

  @override
  void dispose() {
    for (final controller in _typed.values) {
      controller.dispose();
    }
    super.dispose();
  }

  int? _amountOf(AccountToCheck one) => switch (_typed[one.account.name]) {
    null => null,
    final controller => typedTaka(controller),
  };

  void _save() {
    final store = MoneyScope.read(context);
    var next = store.now;
    var saved = 0;
    for (final one in next.accountsToCheck) {
      final amount = _amountOf(one);
      if (amount == null) continue;
      next = next.withChecked(one, amount);
      saved++;
    }
    store.change(next, notice: '$saved ${saved == 1 ? 'amount' : 'amounts'} added');
    Navigator.pop(context);
  }

  void _notMine(AccountToCheck one) {
    final store = MoneyScope.read(context);
    store.change(store.now.withNotMine(one), notice: '${one.account.name} removed');
  }

  void _sameCard(AccountToCheck one, Answer answer) {
    final store = MoneyScope.read(context);
    store.change(store.now.withSameCard(one, answer), notice: answer.done);
  }

  @override
  Widget build(BuildContext context) {
    final toCheck = MoneyScope.of(context).now.accountsToCheck;
    final own = [...toCheck.where((one) => !one.account.isCard)];
    final cards = [...toCheck.where((one) => one.account.isCard)];
    final typed = toCheck.where((one) => _amountOf(one) != null).length;
    return Padding(
      // Keeps the box that is typed in above the phone's keyboard.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: DetailPage(
        title: toCheck.isEmpty ? 'All added' : 'Starting amounts',
        subtitle: toCheck.isEmpty
            ? 'Your totals now include every account.'
            : 'Type what you see in your bank or MFS app. Leave empty any you don’t know yet.',
        children: [
          if (own.isNotEmpty) ListCard(children: [const CardHeading('What you have'), ...own.map(_row)]),
          if (cards.isNotEmpty)
            ListCard(
              children: [
                const CardHeading('What you owe on cards'),
                ...cards.map(_row),
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Paragraph(
                    'Not your limit, only what you’ve spent and not paid.',
                    color: Look.of(context).quietInk,
                  ),
                ),
              ],
            ),
          if (toCheck.isEmpty)
            BigButton('Done', onTap: () => Navigator.pop(context))
          else
            BigButton(
              typed == 0 ? 'Type an amount to save' : 'Save $typed ${typed == 1 ? 'amount' : 'amounts'}',
              onTap: typed == 0 ? null : _save,
            ),
        ],
      ),
    );
  }

  Widget _small(String name, Account account, VoidCallback onTap) => TapArea(
    onTap: onTap,
    label: '$name, ${account.name}',
    child: Container(
      constraints: const BoxConstraints(minHeight: 44, minWidth: 30),
      alignment: Alignment.centerLeft,
      child: Words(name, size: WordSize.small, heavy: true, color: Look.of(context).quietInk),
    ),
  );

  Widget _row(AccountToCheck one) {
    final look = Look.of(context);
    final account = one.account;
    final remove = account.isFromMessages ? 'Not mine' : 'Remove';
    final name = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(account.name, style: wordsStyle(context, WordSize.body, heavy: true)),
        if (account.isFromMessages)
          Text(account.whichOne, style: wordsStyle(context, WordSize.small, color: look.quietInk)),
        Row(
          spacing: 18,
          children: [
            // One that nobody confirmed yet isn't in the list, so there is nothing to change.
            if (one.question == null) _small('Edit', account, () => openFullPage(context, EditAccount(account))),
            Flexible(child: _small(remove, account, () => _notMine(one))),
          ],
        ),
        // The sender writes about a card the person has. A new number can be that card.
        for (final answer in [...?one.question?.answers.where((a) => a.sameAs != null)])
          _small(answer.name, account, () => _sameCard(one, answer)),
      ],
    );
    final box = TakaBox(
      controller: _typed.putIfAbsent(account.name, TextEditingController.new),
      label: account.isCard ? 'What you owe on ${account.name}' : 'What is in ${account.name}',
      onChanged: () => setState(() {}),
    );
    return Container(
      key: ValueKey(account.name),
      padding: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: look.line)),
      ),
      // Below each other when the text is large.
      child: hasLargeText(context)
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [name, box, const SizedBox(height: 10)])
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                AccountIcon(account),
                Expanded(child: name),
                SizedBox(width: 140, child: box),
              ],
            ),
    );
  }
}
