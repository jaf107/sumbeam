import 'package:flutter/widgets.dart';

import '../entries/ask.dart';
import '../money/account.dart';
import '../money/changes.dart';
import '../money/entry.dart';
import '../money/money_store.dart';
import '../money/taka.dart';
import '../shared/ask_amount.dart';
import '../shared/choice_sheet.dart';
import '../shared/open_page.dart';

/// Asks what an account really holds. If that doesn't match, asks where the difference went.
void askForAmount(BuildContext context, Account account) {
  final had = account.amount;
  final isCash = account.kind == AccountKind.cash;
  openFullPage(
    context,
    AskAmount(
      title: account.isCard
          ? 'What you owe on ${account.name}'
          : isCash
          ? 'Cash you have now'
          : 'In ${account.name} now',
      start: had,
      mayBeZero: true,
      help: (typed) {
        if (account.isCard) return 'Not your limit, only what you’ve spent and not paid.';
        if (had == null) return 'It joins your total when you save.';
        if (typed != had) return 'Sumbeam had ${showTaka(had)}.';
        return isCash ? 'Count the notes you have.' : 'Type what you see in your bank or MFS app.';
      },
      onSave: (now) => _save(context, account, now),
    ),
  );
}

void _save(BuildContext context, Account account, int now) {
  final store = MoneyScope.read(context);
  final had = account.amount;
  final next = store.now.withAmount(account.name, now);
  // A card holds debt, so more on a card means less money, just like less in a bank.
  final missing = had == null ? 0 : (account.isCard ? now - had : had - now);
  final isCash = account.kind == AccountKind.cash;

  // Less than a taka is only rounding, since whole taka are typed.
  if (missing.abs() < 100 || (missing < 0 && !isCash)) {
    return store.change(next, notice: 'Balance changed');
  }
  store.change(next);
  if (missing > 0) {
    _askAboutMissing(context, account, missing);
  } else {
    _askAboutExtraCash(context, account, -missing);
  }
}

void _askAboutMissing(BuildContext context, Account account, int missing) {
  final isCash = account.kind == AccountKind.cash;
  showQuestion(
    context,
    title: account.isCard
        ? '${showTaka(missing)} more than Sumbeam knew'
        : '${showTaka(missing)} less than ${isCash ? 'expected' : 'Sumbeam knew'}',
    text: isCash ? 'Did you spend it?' : 'Some spending from ${account.name} may be missing.',
    firstIsMain: true,
    answers: [
      (isCash ? 'Yes, add it as cash spending' : 'Add it as spending', () => _askCategory(context, account, missing)),
      ('Just correct the balance', () {}),
    ],
  );
}

void _askCategory(BuildContext context, Account account, int amount) => askCategory(
  context,
  title: 'What was it for?',
  onChoose: (category) => _addFound(
    context,
    kind: EntryKind.spent,
    name: account.kind == AccountKind.cash ? 'Cash spending' : 'Not recorded',
    category: category,
    amount: amount,
    account: account.name,
    notice: '${showTaka(amount)} added as $category',
  ),
);

void _askAboutExtraCash(BuildContext context, Account cash, int extra) => showQuestion(
  context,
  title: '${showTaka(extra)} more than expected',
  text: 'Where did it come from?',
  answers: [
    ('From one of my accounts', () => _askWhereCashCameFrom(context, cash, extra)),
    (
      'Someone gave it to me',
      () => _addFound(
        context,
        kind: EntryKind.income,
        name: 'Cash received',
        category: 'Income',
        amount: extra,
        account: cash.name,
        notice: 'Added ${showTaka(extra)} as income',
      ),
    ),
    ('Just correct it', () {}),
  ],
);

void _askWhereCashCameFrom(BuildContext context, Account cash, int extra) => askAccount(
  context,
  title: 'From which account?',
  text: 'It counts as a transfer, not income.',
  except: cash.name,
  withCards: false,
  onChoose: (from) {
    final store = MoneyScope.read(context);
    final money = store.now;
    final counted = money.accountCalled(cash.name)!.amount!;
    final moved = money.withEntry(
      Entry(
        id: money.newId,
        kind: EntryKind.moved,
        day: money.today,
        name: 'Cash withdrawal',
        category: 'Transfer',
        amount: extra,
        account: from,
        toAccount: cash.name,
      ),
    );
    // The cash was already counted, so only the other account changes.
    store.change(moved.withAmount(cash.name, counted), notice: '${showTaka(extra)} moved to cash');
  },
);

/// The amount in the account is already right, so the entry only explains it.
void _addFound(
  BuildContext context, {
  required EntryKind kind,
  required String name,
  required String category,
  required int amount,
  required String account,
  required String notice,
}) {
  final store = MoneyScope.read(context);
  final money = store.now;
  store.change(
    money.withEntryOnly(
      Entry(
        id: money.newId,
        kind: kind,
        day: money.today,
        name: name,
        category: category,
        amount: amount,
        account: account,
        source: EntrySource.noMessage,
      ),
    ),
    notice: notice,
  );
}
