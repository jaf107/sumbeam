import '../money/account.dart';
import '../money/entry.dart';
import '../money/my_money.dart';
import '../money/taka.dart';

/// What is filled in so far on the Add screen.
class NewEntry {
  const NewEntry({
    this.kind = EntryKind.spent,
    this.amount,
    this.name = '',
    this.category = 'Food',
    this.incomeKind = 'Salary',
    required this.account,
    this.toAccount,
    required this.day,
  });

  /// Starts with cash, because everything else arrives by itself.
  factory NewEntry.startingWith(MyMoney money) {
    final cash = money.accounts.where((a) => a.kind == AccountKind.cash).firstOrNull ?? money.accounts.firstOrNull;
    final other = money.accounts.where((a) => a != cash && !a.isCard).firstOrNull;
    return NewEntry(account: cash?.name, toAccount: other?.name, day: money.today);
  }

  final EntryKind kind;
  final int? amount;
  final String name;
  final String category;
  final String incomeKind;

  /// Null only when the person has no account yet.
  final String? account;
  final String? toAccount;
  final DateTime day;

  NewEntry copyWith({
    EntryKind? kind,
    String? name,
    String? category,
    String? incomeKind,
    String? account,
    String? toAccount,
    DateTime? day,
  }) => NewEntry(
    kind: kind ?? this.kind,
    amount: amount,
    name: name ?? this.name,
    category: category ?? this.category,
    incomeKind: incomeKind ?? this.incomeKind,
    account: account ?? this.account,
    toAccount: toAccount ?? this.toAccount,
    day: day ?? this.day,
  );

  NewEntry withAmount(int? amount) => NewEntry(
    kind: kind,
    amount: amount,
    name: name,
    category: category,
    incomeKind: incomeKind,
    account: account,
    toAccount: toAccount,
    day: day,
  );

  /// Money can't move from an account to itself, so choosing the same one twice swaps the two.
  NewEntry withAccounts({String? from, String? to}) {
    if (from != null) return copyWith(account: from, toAccount: from == toAccount ? account : toAccount);
    return copyWith(toAccount: to, account: to == account ? toAccount : account);
  }

  bool get isReady => (amount ?? 0) > 0 && account != null && (kind != EntryKind.moved || toAccount != null);

  /// Spending of the same amount on the same day, which may be this very payment.
  Entry? twinIn(MyMoney money) => kind != EntryKind.spent || amount == null
      ? null
      : money.entries.where((e) => e.kind == kind && e.wholeAmount == amount && e.day == day).firstOrNull;

  /// The line under the amount, and whether it is a warning.
  (String, bool) help(MyMoney money) {
    final account = this.account == null ? null : money.accountCalled(this.account!);
    if (account == null) return ('Add an account first, so Sumbeam knows where the money is.', true);
    if (kind == EntryKind.moved && toAccount == null) return ('Add another account to move money to.', true);
    final amount = this.amount ?? 0;
    if (amount == 0) {
      return kind == EntryKind.moved
          ? ('Between your own accounts, so it isn’t spending.', false)
          : ('Bank and bKash entries arrive by themselves.', false);
    }
    final twin = twinIn(money);
    if (twin != null) return ('There’s already ${showTaka(amount)} at ${twin.shownName} that day.', true);

    final has = account.amount;
    if (has == null) return ('', false);
    final leaves = kind != EntryKind.income;
    if (account.isCard) {
      final owed = has + (leaves ? amount : -amount);
      return owed < 0
          ? ('That’s more than you owe on ${account.name}.', true)
          : ('You’ll owe ${showTaka(owed)} on ${account.name}.', false);
    }
    if (leaves && amount > has) {
      return has <= 0
          ? ('There’s nothing left in ${account.name}.', true)
          : ('That’s more than the ${showTaka(has)} in ${account.name}.', true);
    }
    if (kind == EntryKind.moved) {
      return ('${showTaka(amount)} leaves ${account.name} and reaches $toAccount.', false);
    }
    return ('${showTaka(has + (leaves ? -amount : amount))} in ${account.name} after this.', false);
  }

  Entry toEntry(String id) {
    final name = this.name.trim();
    final (standIn, category) = switch (kind) {
      EntryKind.spent => (this.category, this.category),
      EntryKind.income => (incomeKind, 'Income'),
      EntryKind.moved => ('Move to $toAccount', 'Transfer'),
    };
    return Entry(
      id: id,
      kind: kind,
      day: day,
      name: name.isEmpty ? standIn : name,
      category: category,
      amount: amount!,
      account: account!,
      toAccount: kind == EntryKind.moved ? toAccount : null,
      interest: kind == EntryKind.income && incomeKind == 'Interest' ? Interest.added : null,
    );
  }

  String get notice => switch (kind) {
    EntryKind.spent => 'Added ${showTaka(amount!)} to $category',
    EntryKind.income => 'Added ${showTaka(amount!)} as money in',
    EntryKind.moved => 'Moved ${showTaka(amount!)} to $toAccount',
  };
}
