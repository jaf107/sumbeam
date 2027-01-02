import '../look/icons.dart';
import '../money/expected.dart';
import '../money/investment.dart';
import '../money/monthly_bill.dart';
import 'read_entries.dart';
import 'rows.dart';

/// Turns the tables about what is still to come into bills, expected money and investments.
class ReadPlans {
  ReadPlans(this._tables, this._accounts);

  final Tables _tables;

  /// Names by id.
  final Map<String, String> _accounts;

  late final _billName = billNames(_tables);

  List<MonthlyBill> get bills => [
    for (final row in _tables['expected'])
      if (row['direction'] == 'out')
        if ((row.amount('amount_minor'), row.amount('day_of_month')) case (final amount?, final date?))
          MonthlyBill(
            name: _billName(row.text('name')),
            amount: amount,
            date: date,
            icon: row.text('name').toLowerCase().contains('rent') ? AppIcon.home : AppIcon.bill,
            doneUntil: row.date('done_until') ?? row.dayOf('created_at')!,
            doneBecause: switch (row.textOrNull('done_because')) {
              'paid' => 'Already paid',
              'skipped' => 'Skipped',
              _ => null,
            },
          ),
  ];

  List<Expected> expected(String mainAccount) => [
    for (final row in _tables['expected'])
      if (row['direction'] == 'in')
        Expected(
          name: row['type'] == 'salary' ? Expected.salary : row.text('name'),
          amount: row.amount('amount_minor'),
          when: switch (row.date('next_on')) {
            final day? => When(day, isRough: row.yes('is_rough')),
            null => null,
          },
          everyMonth: row['repeats'] == 'monthly',
          date: row.amount('day_of_month'),
          into: _accounts[row['account_id']] ?? mainAccount,
        ),
  ];

  Map<String, DateTime> get asksAgainOn => {
    for (final row in [..._tables['expected'], ..._tables['investments']]) row.text('name'): ?row.date('asks_again_on'),
  };

  List<Investment> get investments => [for (final row in _tables['investments']) _investment(row)];

  Investment _investment(Row row) {
    bool isThis(Row other) => other['investment_id'] == row['id'];
    final moves = [..._tables['investment_moves'].where(isThis)];
    final putIn = row.amount('put_in_minor') ?? 0;
    final back = row.amount('came_back_minor') ?? 0;
    final isFinished = row['finished_at'] != null;
    final value = _tables['investment_values'].where(isThis).firstOrNull;
    return Investment(
      name: row.text('name'),
      kind: switch (row.text('kind')) {
        'monthly' => InvestmentKind.monthly,
        'has_end' => InvestmentKind.hasEnd,
        'provident_fund' => InvestmentKind.providentFund,
        _ => InvestmentKind.other,
      },
      // What came back early is no longer in, until it is over and everything is added up.
      putIn: isFinished ? putIn : putIn - back,
      partsBack: isFinished ? 0 : back,
      paidOut: isFinished ? back : null,
      worth: value?.amount('amount_minor'),
      checkedOn: value?.date('checked_on'),
      monthly: row.amount('monthly_minor'),
      monthlyDay: row.amount('monthly_day'),
      fromAccount: _accounts[row['account_id']],
      startedOn: row.date('started_on'),
      stoppedOn: row.date('stopped_on'),
      endsOn: row.date('ends_on'),
      endIsRough: row.yes('end_is_rough'),
      expected: row.amount('expected_minor'),
      payments: [
        for (final move in moves)
          if (move['type'] == 'put_in') (move.date('moved_on')!, move.amount('amount_minor')!),
      ],
      isHalal: switch (row.textOrNull('halal')) {
        'yes' => true,
        'no' => false,
        _ => null,
      },
    );
  }
}
