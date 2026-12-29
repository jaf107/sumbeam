import '../money/expected.dart';
import '../money/investment.dart';
import '../money/monthly_bill.dart';
import '../money/my_money.dart';
import 'change.dart';
import 'saved.dart';

/// Finds what changed in bills, expected money and investments.
class SavePlans {
  const SavePlans(this._before, this._after, this._saved, this._now);

  final MyMoney _before;
  final MyMoney _after;
  final Saved _saved;
  final String _now;

  List<Change> get all => [
    ..._changed(_before.bills, _after.bills, (b) => b.name, _bill, 'expected', _saved.bill, 'stopped_at'),
    ..._changed(_before.expected, _after.expected, (e) => e.name, _expected, 'expected', _saved.expected, 'stopped_at'),
    ..._changed(
      _before.investments,
      _after.investments,
      (i) => i.name,
      _investment,
      'investments',
      _saved.investment,
      'untracked_at',
    ),
    ..._worth,
  ];

  /// Writes what is new or different, and marks what is gone with the time it went.
  List<Change> _changed<T>(
    List<T> before,
    List<T> after,
    String Function(T) nameOf,
    Map<String, Object?> Function(T) rowOf,
    String table,
    String Function(String name) idOf,
    String goneAt,
  ) {
    final old = {for (final one in before) nameOf(one): one};
    final names = {for (final one in after) nameOf(one)};
    bool asksOtherwise(String name) => _before.asksAgainOn[name] != _after.asksAgainOn[name];
    return [
      for (final one in after)
        if (!identical(old[nameOf(one)], one) || asksOtherwise(nameOf(one)))
          Change.put(table, {
            'id': idOf(nameOf(one)),
            'name': nameOf(one),
            ...rowOf(one),
            'asks_again_on': dateText(_after.asksAgainOn[nameOf(one)]),
            goneAt: null,
          }),
      for (final name in old.keys)
        if (!names.contains(name)) Change.put(table, {'id': idOf(name), goneAt: _now}),
    ];
  }

  static Map<String, Object?> _bill(MonthlyBill bill) => {
    'direction': 'out',
    'type': 'bill',
    'repeats': 'monthly',
    'amount_minor': bill.amount,
    'day_of_month': bill.date,
    'done_until': dateText(bill.doneUntil),
    'done_because': switch (bill.doneBecause) {
      null => null,
      'Skipped' => 'skipped',
      _ => 'paid',
    },
  };

  Map<String, Object?> _expected(Expected one) => {
    'direction': 'in',
    'type': one.isSalary ? 'salary' : 'other',
    'repeats': one.everyMonth ? 'monthly' : 'once',
    'amount_minor': one.amount,
    'day_of_month': one.date,
    'next_on': dateText(one.when?.day),
    'is_rough': one.when?.isRough ?? false,
    'account_id': _saved.accountOrNull(one.into),
  };

  Map<String, Object?> _investment(Investment one) => {
    'kind': switch (one.kind) {
      InvestmentKind.monthly => 'monthly',
      InvestmentKind.hasEnd => 'has_end',
      InvestmentKind.providentFund => 'provident_fund',
      InvestmentKind.other => 'other',
    },
    'put_in_minor': one.isFinished ? one.savedPutIn : one.savedPutIn + one.partsBack,
    'came_back_minor': one.paidOut ?? one.partsBack,
    'finished_at': one.isFinished ? _now : null,
    'monthly_minor': one.monthly,
    'monthly_day': one.monthlyDay,
    'account_id': _saved.accountOrNull(one.fromAccount),
    'started_on': dateText(one.startedOn),
    'stopped_on': dateText(one.stoppedOn),
    'ends_on': dateText(one.endsOn),
    'end_is_rough': one.endIsRough,
    'expected_minor': one.expected,
    'halal': switch (one.isHalal) {
      true => 'yes',
      false => 'no',
      null => null,
    },
  };

  /// What it is worth keeps its history. Undo takes the newest one away.
  List<Change> get _worth => [
    for (final one in _after.investments)
      if (_before.investments.where((i) => i.name == one.name).firstOrNull case final old)
        if (old?.worth != one.worth || old?.checkedOn != one.checkedOn) ...[
          if (old?.checkedOn case final checkedOn?)
            if (one.checkedOn?.isBefore(checkedOn) ?? true)
              Change.delete('investment_values', {
                'investment_id': _saved.investment(one.name),
                'checked_on': dateText(checkedOn),
              }),
          if ((one.worth, one.checkedOn) case (final worth?, final checkedOn?))
            Change.put('investment_values', {
              'investment_id': _saved.investment(one.name),
              'checked_on': dateText(checkedOn),
              'amount_minor': worth,
            }),
        ],
  ];
}
