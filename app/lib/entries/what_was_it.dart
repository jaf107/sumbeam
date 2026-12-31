import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../money/changes.dart';
import '../money/days.dart';
import '../money/entry.dart';
import '../money/loans.dart';
import '../money/money_store.dart';
import '../money/taka.dart';
import '../shared/choice_sheet.dart';
import '../shared/same_height.dart';
import '../shared/small_parts.dart';
import 'ask.dart';

/// What an entry was: spending, a loan, a card bill or a move between own accounts. Only spending and income count.
class WhatWasIt extends StatelessWidget {
  const WhatWasIt(this.entry, {super.key});

  final Entry entry;

  static const _says = {
    'spent': 'Counts as spending.',
    'lent': 'Not counted as spending. Shows under “Owed to you”.',
    'moved': 'Moved, not spent.',
    'income': 'Counts as income.',
    'borrowed': 'Not counted as income. Shows under “You owe”.',
    'paid to you': 'Not counted as income. Takes it off “Owed to you”.',
    'paid by you': 'Not counted as spending. Takes it off “You owe”.',
    'work': 'Not counted as spending. Shows under “Office owes”.',
    'paid by office': 'Not counted as income. Takes it off “Office owes”.',
  };

  @override
  Widget build(BuildContext context) {
    final money = MoneyScope.of(context).now;
    final isIn = entry.kind == EntryKind.income;
    final isMoved = entry.kind == EntryKind.moved;
    final isBill = isMoved && (money.accountCalled(entry.toAccount ?? '')?.isCard ?? false);
    void save(Entry changed, String notice) {
      final store = MoneyScope.read(context);
      // Only spending can be split, so the parts go (T13).
      store.change(
        store.now.withChanged(entry, changed),
        notice: entry.isSplit && !changed.isSplit ? 'Split removed' : notice,
      );
    }

    // A move becomes spending again with a category to pick later, as before.
    final plain = isMoved ? entry.asSpending(category: 'Other') : entry.copyWith(loan: null, paidBack: 0);
    void moveTo(String name) => save(
      entry.copyWith(kind: EntryKind.moved, category: 'Transfer', toAccount: name, paidBack: 0, loan: null),
      'No longer counted as spending',
    );
    void moveFrom(String name) => save(
      entry.copyWith(
        kind: EntryKind.moved,
        category: 'Transfer',
        account: name,
        toAccount: entry.account,
        paidBack: 0,
        loan: null,
      ),
      'No longer counted as income',
    );
    final (choices, said) = isIn
        ? (
            [
              _choice('Income', AppIcon.plus, entry.loan == null, () => save(plain, 'Counted as income')),
              _choice(
                'I borrowed it',
                AppIcon.people,
                entry.loan == Loan.borrowed,
                () => save(plain.copyWith(loan: Loan.borrowed), 'Not counted as income'),
              ),
              _choice(
                'My own account',
                AppIcon.swap,
                false,
                () => askAccount(context, title: 'From which account?', except: entry.account, onChoose: moveFrom),
              ),
              if (entry.loan == Loan.lent) _choice('Paid back to you', AppIcon.back, true, () {}),
              if (entry.loan == Loan.work) _choice('Paid back by office', AppIcon.back, true, () {}),
            ],
            switch (entry.loan) {
              null => 'income',
              Loan.borrowed => 'borrowed',
              Loan.lent => 'paid to you',
              Loan.work => 'paid by office',
            },
          )
        : (
            [
              _choice(
                'Spending',
                AppIcon.shopping,
                !isMoved && entry.loan == null,
                () => save(plain, 'Counted as spending'),
              ),
              _choice(
                'I lent it',
                AppIcon.people,
                !isMoved && entry.loan == Loan.lent,
                () => save(plain.copyWith(loan: Loan.lent), 'Not counted as spending'),
              ),
              // The words of the Inbox's answer for a card bill.
              _choice(
                'Card bill paid',
                AppIcon.card,
                isBill,
                () =>
                    askAccount(context, title: 'Which card?', except: entry.account, onlyCards: true, onChoose: moveTo),
              ),
              _choice(
                'My own account',
                AppIcon.swap,
                isMoved && !isBill,
                () => askAccount(
                  context,
                  title: 'To which account?',
                  except: entry.account,
                  withCards: false,
                  onChoose: moveTo,
                ),
              ),
              // Last, so the four choices above stay where they were.
              _choice(
                'Work cost',
                AppIcon.work,
                !isMoved && entry.loan == Loan.work,
                () => save(plain.copyWith(loan: Loan.work), 'Not counted as spending'),
              ),
              if (!isMoved && entry.loan == Loan.borrowed) _choice('Paid back a loan', AppIcon.back, true, () {}),
            ],
            isMoved
                ? 'moved'
                : switch (entry.loan) {
                    null => 'spent',
                    Loan.lent => 'lent',
                    Loan.borrowed => 'paid by you',
                    Loan.work => 'work',
                  },
          );
    return ListCard(
      children: [
        const CardHeading('What was it?'),
        ChoiceButtons(choices),
        Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 10),
          child: SteadyText(_says[said]!, others: [..._says.values]),
        ),
      ],
    );
  }

  static SheetChoice _choice(String name, AppIcon icon, bool isChosen, VoidCallback onTap) =>
      SheetChoice(name: name, icon: icon, isChosen: isChosen, onTap: isChosen ? () {} : onTap);
}

/// What came back of a loan so far, and the entry that brought it.
class PaidBackRow extends StatelessWidget {
  const PaidBackRow(this.entry, {super.key});

  final Entry entry;

  @override
  Widget build(BuildContext context) => ListRow(
    icon: AppIcon.link,
    name: 'Paid back?',
    detail: entry.paidBack == 0
        ? 'Link an entry'
        : '${showTaka(entry.paidBack)} of ${showTaka(entry.wholeAmount)}${entry.owed == 0 ? ', all of it' : ''}',
    hasLine: false,
    hasArrow: entry.owed > 0,
    onTap: entry.owed == 0 ? null : () => _link(context),
  );

  void _link(BuildContext context) {
    final store = MoneyScope.read(context);
    final found = store.now.paybacksFor(entry);
    showChoices(
      context,
      title: 'Which entry paid it back?',
      text: found.isEmpty
          ? 'Nothing fits yet. When the money comes, add it if no message tells about it, then link it here.'
          : '${showTaka(entry.owed)} is still owed.',
      choices: [
        for (final other in found.take(8))
          SheetChoice(
            name: '${other.shownName}, ${showTaka(other.amount)}, ${other.day.shortName}',
            icon: AppIcon.link,
            onTap: () {
              final now = store.now;
              final loan = now.entries.firstWhere((e) => e.id == entry.id);
              final back = loan.loan == Loan.work || other.amount < loan.owed ? other.amount : loan.owed;
              store.change(now.withPayback(loan, other), notice: '${showTaka(back)} paid back');
            },
          ),
      ],
    );
  }
}

/// For a work cost the office paid only part of: the rest becomes spending, on the cost's own day.
class RestSpentRow extends StatelessWidget {
  const RestSpentRow(this.entry, {super.key});

  final Entry entry;

  @override
  Widget build(BuildContext context) => ListRow(
    icon: AppIcon.shopping,
    name: 'Office won’t pay the rest',
    detail: '${showTaka(entry.owed)} becomes spending',
    hasArrow: true,
    onTap: () {
      final store = MoneyScope.read(context);
      store.change(store.now.withRestSpent(entry), notice: '${showTaka(entry.owed)} counted as spending');
    },
  );
}
