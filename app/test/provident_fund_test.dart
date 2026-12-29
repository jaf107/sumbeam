import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/loading/read_money.dart';
import 'package:sumbeam/loading/rows.dart';
import 'package:sumbeam/money/changes.dart';
import 'package:sumbeam/money/coming_up.dart';
import 'package:sumbeam/money/days.dart';
import 'package:sumbeam/money/investment.dart';
import 'package:sumbeam/money/my_money.dart';
import 'package:sumbeam/saving/changes_between.dart';
import 'package:sumbeam/saving/saved.dart';

/// A provident fund: ৳1,00,000 on the October statement, ৳5,000 a month. Everything here is invented.
Row _fund({int? day, String? stoppedOn}) => {
  'id': 'pf',
  'name': 'Provident fund',
  'kind': 'provident_fund',
  'put_in_minor': 10000000,
  'started_on': '2026-10-01',
  'monthly_minor': 500000,
  'monthly_day': day,
  'stopped_on': stoppedOn,
};

Row _salary(String id, String on) => {
  'id': id,
  'key': 'key-$id',
  'kind': 'money_in',
  'to_account': 'bank',
  'amount_minor': 9000000,
  'currency': 'BDT',
  'happened_at': '${on}T04:00:00Z',
  'label': 'salary',
  'source': 'message',
};

Tables _tables(Row fund, {List<Row> salaries = const []}) => Tables({
  'accounts': [
    {'id': 'bank', 'name': 'Bank', 'type': 'bank', 'status': 'open'},
  ],
  'investments': [fund],
  'shown_entries': salaries,
});

MyMoney _read(Row fund, {List<Row> salaries = const []}) =>
    readMoney(_tables(fund, salaries: salaries), today: day(2026, 12, 29));

Investment _fundOf(MyMoney money) => money.investments.single;

void main() {
  test('with a day, each month after the statement month adds the monthly amount', () {
    final fund = _fundOf(_read(_fund(day: 1)));
    expect(fund.fromSalary, [(day(2026, 12, 1), 500000), (day(2026, 11, 1), 500000)]);
    expect(fund.putIn, 11000000);
  });

  test('following the salary, a month adds only when the salary arrived, and never in the statement month', () {
    final fund = _fundOf(
      _read(
        _fund(),
        salaries: [
          _salary('oct', '2026-10-25'), // the statement already has it
          _salary('nov', '2026-11-25'),
          _salary('nov-bonus', '2026-11-28'), // one month counts once
          // December's salary isn't coming, so nothing is added.
        ],
      ),
    );
    expect(fund.fromSalary, [(day(2026, 11, 25), 500000)]);
    expect(fund.putIn, 10500000);
    expect(_read(_fund()).investments.single.putIn, 10000000, reason: 'no salary arrived, so nothing is added');
  });

  test('after "Stop adding each month" nothing more goes in, and what is in stays', () {
    final fund = _fundOf(_read(_fund(day: 1, stoppedOn: '2026-11-15')));
    expect(fund.fromSalary, [(day(2026, 11, 1), 500000)]);
    expect(fund.putIn, 10500000);
    final money = _read(_fund(day: 1));
    final stopped = money.withInvestment(_fundOf(money).stoppedAdding(money.today));
    expect(_fundOf(stopped).stoppedOn, money.today);
  });

  test('what is saved is never the months the app adds, so a reload doesn’t count them twice', () {
    final tables = _tables(_fund(day: 1));
    final money = readMoney(tables, today: day(2026, 12, 29));
    final changed = money.withInvestment(_fundOf(money).withHalal(true));
    final row = changesBetween(
      money,
      changed,
      Saved.from(tables, money),
      now: DateTime.utc(2026, 12, 29),
    ).singleWhere((c) => c.table == 'investments').row;
    expect((row['put_in_minor'], row['kind'], row['started_on']), (10000000, 'provident_fund', '2026-10-01'));
  });

  test('a new monthly amount starts this month, and the months before keep what they added', () {
    final money = _read(_fund(day: 1));
    final changed = _fundOf(money).withFundMonthly(700000, 1, money.today);
    expect((changed.putIn, changed.savedPutIn, changed.startedOn), (11000000, 11000000, day(2026, 12, 1)));
    expect(changed.withMonthsAdded(const [], day(2027, 1, 2)).putIn, 11700000);
  });

  test('a fund is never in Coming up, since the person pays nothing', () {
    final money = _read(_fund(day: 1));
    expect(money.investments, hasLength(1));
    expect([for (final one in money.goingOut) one.name], isNot(contains('Provident fund')));
  });
}
