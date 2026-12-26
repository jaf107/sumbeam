import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/made_up/december.dart';
import 'package:sumbeam/money/account.dart';
import 'package:sumbeam/money/changes.dart';
import 'package:sumbeam/money/entry.dart';
import 'package:sumbeam/money/money_store.dart';
import 'package:sumbeam/money/my_money.dart';
import 'package:sumbeam/money/taka.dart';

int _in(MyMoney money, String account) => money.accountCalled(account)!.amount!;

int _spent(MyMoney money) =>
    money.entries.where((e) => e.kind == EntryKind.spent).fold(0, (sum, entry) => sum + entry.amount);

Entry _entry(EntryKind kind, String account, {String? to}) => Entry(
  id: 'new',
  kind: kind,
  day: december.today,
  name: 'Test',
  category: 'Food',
  amount: taka(100),
  account: account,
  toAccount: to,
);

void main() {
  test('an entry moves money out of or into its account', () {
    expect(_in(december.withEntry(_entry(EntryKind.spent, 'Cash')), 'Cash'), taka(4100));
    expect(_in(december.withEntry(_entry(EntryKind.income, 'Cash')), 'Cash'), taka(4300));
    final moved = december.withEntry(_entry(EntryKind.moved, 'BRAC Bank', to: 'Cash'));
    expect(_in(moved, 'Cash'), taka(4300));
    expect(moved.have, december.have);
  });

  test('spending on a card adds to what is owed, and never touches the total', () {
    final after = december.withEntry(_entry(EntryKind.spent, 'BRAC card'));
    expect(_in(after, 'BRAC card'), taka(18740));
    expect(after.have, december.have);
  });

  test('paying a card bill is a move, not spending', () {
    final paid = december.withCardPaid(december.accountCalled('BRAC card')!, from: 'BRAC Bank');
    expect(_in(paid, 'BRAC card'), taka(18640 - 15400));
    expect(_in(paid, 'BRAC Bank'), taka(86400 - 15400));
    expect(paid.accountCalled('BRAC card')!.toPay, 0);
    expect(_spent(paid), _spent(december));
  });

  test('removing an account can keep its entries, and always keeps moves', () {
    final closed = december.withoutAccount('bKash');
    expect(closed.accountCalled('bKash'), isNull);
    expect(closed.entries.length, december.entries.length);

    final deleted = december.withoutAccount('BRAC Bank', alsoItsEntries: true);
    final left = deleted.entries.where((e) => e.account == 'BRAC Bank');
    expect(left, isNotEmpty);
    expect(left.every((e) => e.kind == EntryKind.moved), isTrue);
  });

  test('an account without an amount is left out until it has one', () {
    final added = december.withAccount(const Account(name: 'Nagad', kind: AccountKind.mobileWallet, amount: null));
    expect(added.have, december.have);
    expect(added.withEntry(_entry(EntryKind.spent, 'Nagad')).accountCalled('Nagad')!.amount, isNull);
    expect(added.withAmount('Nagad', taka(500)).have, december.have + taka(500));
  });

  test('undo brings back the money from before the last change', () {
    final store = MoneyStore(december);
    store.change(december.withoutAccount('Cash'), notice: 'Cash removed');
    expect(store.canUndo, isTrue);
    store.undo();
    expect(store.now, same(december));
    expect(store.notice, isNull);
  });
}
