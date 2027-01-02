import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/home/home_choice.dart';
import 'package:sumbeam/loading/read_money.dart';
import 'package:sumbeam/loading/rows.dart';
import 'package:sumbeam/money/days.dart';
import 'package:sumbeam/money/found_monthly.dart';
import 'package:sumbeam/money/my_money.dart';
import 'package:sumbeam/money/plan_changes.dart';
import 'package:sumbeam/saving/changes_between.dart';
import 'package:sumbeam/saving/saved.dart';
import 'package:sumbeam/settings/entries_file.dart';

/// C27: names from messages are made readable where entries are loaded, so every screen gets them that way.
Row _entry(String id, String kind, String party, String at, {Row more = const {}}) => {
  'id': id,
  'kind': kind,
  kind == 'spend' ? 'from_account' : 'to_account': 'bank',
  'amount_minor': 100000,
  'currency': 'BDT',
  'happened_at': '${at}T08:00:00Z',
  'party': party,
  'source': 'message',
  ...more,
};

Tables _tables({List<Row> entries = const [], List<Row> bills = const [], List<Row> settings = const []}) => Tables({
  'settings': settings,
  'accounts': [
    {'id': 'bank', 'name': 'Bank', 'type': 'bank', 'status': 'open', 'islamic': false},
  ],
  'categories': [
    {'id': 'f', 'name': 'Food'},
  ],
  'shops': [
    {'name': 'SAMPLE INTERNET', 'category_id': 'f'},
  ],
  'shown_entries': entries,
  'expected': bills,
});

MyMoney _read(Tables tables) => readMoney(tables, today: day(2026, 12, 25));

final _monthly = [
  _entry('a', 'spend', 'SAMPLE INTERNET', '2026-10-10'),
  _entry('b', 'spend', 'SAMPLE INTERNET', '2026-11-10'),
  _entry('c', 'spend', 'SAMPLE INTERNET', '2026-12-10'),
];

void main() {
  test('no name from a message reaches a screen or the file in capitals', () {
    final money = _read(_tables(entries: [..._monthly, _entry('d', 'money_in', 'RUPA SAMPLE', '2026-12-12')]));
    expect({for (final e in money.entries) e.name}, {'Sample Internet', 'Rupa Sample'});
    expect(money.entries.map(groupOf), contains('Rupa Sample'));
    expect(money.foundBills.single.bill.name, 'Sample Internet');
    expect(entriesFile(money), isNot(anyOf(contains('SAMPLE'), contains('RUPA'))));
  });

  test('a shop sorted earlier keeps its category', () {
    final money = _read(_tables(entries: _monthly));
    expect({for (final e in money.entries) e.category}, {'Food'});
    expect(money.learned, {'Sample Internet': 'Food'});
  });

  test('a name the person typed stays as typed', () {
    final typed = _entry('a', 'spend', 'SAMPLE SHOP', '2026-12-10', more: {'source': 'manual'});
    expect(_read(_tables(entries: [typed])).entries.single.name, 'SAMPLE SHOP');
  });

  test('a kind of income the person made keeps its own name', () {
    final kinds = {
      'own_income_kinds': ['EID GIFTS'],
    };
    final money = _read(_tables(entries: [_entry('a', 'money_in', 'EID GIFTS', '2026-12-10')], settings: [kinds]));
    expect(money.entries.single.name, 'EID GIFTS');
    expect(money.incomeKinds, contains('EID GIFTS'));
  });

  test('a bill saved in capitals shows calmly, is not asked about again, and stays the same bill', () {
    Row bill(String id, String name) => {
      'id': id,
      'name': name,
      'direction': 'out',
      'amount_minor': 100000,
      'day_of_month': 10,
      'done_until': '2026-12-10',
      'created_at': '2026-11-01T00:00:00Z',
    };
    final tables = _tables(entries: _monthly, bills: [bill('x', 'SAMPLE INTERNET'), bill('y', 'MY TYPED BILL')]);
    final money = _read(tables);
    expect(money.bills.map((b) => b.name), ['Sample Internet', 'MY TYPED BILL']);
    expect(money.foundBills, isEmpty);
    final saved = Saved.from(tables, money);
    expect(changesBetween(money, money, saved, now: DateTime.utc(2026, 12, 25)), isEmpty);
    final gone = changesBetween(money, money.withoutBill('Sample Internet'), saved, now: DateTime.utc(2026, 12, 25));
    expect(gone.single.row['id'], 'x');
  });
}
