import 'package:flutter/widgets.dart';

import '../money/account.dart';
import '../money/changes.dart';
import '../money/entry.dart';
import '../money/money_store.dart';
import '../money/taka.dart';
import '../shared/choice_sheet.dart';

/// Removes an account at once when nothing hangs on it. Otherwise asks what should happen to its entries.
void askToRemove(BuildContext context, Account account) {
  final store = MoneyScope.read(context);
  final money = store.now;
  final name = account.name;
  void remove() => store.change(store.now.withoutAccount(name), notice: '$name removed');

  if (!money.entries.any((e) => e.account == name || e.toAccount == name)) return remove();

  final spent = money.entries
      .where((e) => e.kind == EntryKind.spent && e.account == name)
      .fold(0, (sum, e) => sum + e.amount);
  showQuestion(
    context,
    title: 'Remove $name?',
    text:
        'Removing it keeps your past spending right.'
        '${spent > 0 ? ' Deleting its entries takes ${showTaka(spent)} off what you spent.' : ''}',
    firstIsMain: true,
    destructive: 'Delete it and its entries',
    answers: [
      ('Remove it, keep its entries', remove),
      (
        'Delete it and its entries',
        () =>
            store.change(store.now.withoutAccount(name, alsoItsEntries: true), notice: '$name and its entries deleted'),
      ),
      ('Cancel', () {}),
    ],
  );
}
