import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/loading/read_money.dart';
import 'package:sumbeam/loading/rows.dart';
import 'package:sumbeam/money/changes.dart';
import 'package:sumbeam/money/days.dart';
import 'package:sumbeam/money/my_money.dart';
import 'package:sumbeam/saving/changes_between.dart';
import 'package:sumbeam/saving/saved.dart';

/// Money left the bank without a message, and the person says it went to Cash. Everything here is invented.
final _tables = Tables({
  'accounts': [
    {'id': 'bank', 'name': 'Bank', 'type': 'bank', 'status': 'open'},
    {'id': 'cash', 'name': 'Cash', 'type': 'cash', 'status': 'open'},
  ],
  'account_amounts': [
    {'account_id': 'bank', 'amount_minor': 900000, 'source': 'message'},
    {'account_id': 'cash', 'amount_minor': 100000, 'source': 'typed', 'typed_at': '2026-12-01T00:00:00Z'},
  ],
  'questions': [
    {
      'id': 'q',
      'key': 'k',
      'type': 'missing_money',
      'detail': {
        'account': 'bank',
        'currency': 'BDT',
        'minor': -50000,
        'after': DateTime.utc(2026, 12, 8).millisecondsSinceEpoch,
        'before': DateTime.utc(2026, 12, 10).millisecondsSinceEpoch,
      },
    },
  ],
});

void main() {
  test('"Moved to Cash" adds the money to Cash, Undo takes it off, and both are saved as worked out', () {
    final money = readMoney(_tables, today: day(2026, 12, 12));
    final question = money.questions.single;
    final toCash = question.answers.firstWhere((a) => a.name == 'Cash');
    int amountOf(MyMoney m, String name) => m.accountCalled(name)!.amount!;

    final moved = money.withAnswer(question.id, toCash);
    expect((amountOf(moved, 'Cash'), amountOf(moved, 'Bank')), (150000, 900000));
    final undone = moved.withoutAnswer(question.id);
    expect((amountOf(undone, 'Cash'), amountOf(undone, 'Bank')), (100000, 900000));

    List<(Object?, Object?)> balances(MyMoney before, MyMoney after) => [
      for (final c in changesBetween(before, after, Saved.from(_tables, before), now: DateTime.utc(2026, 12, 12)))
        if (c.table == 'balances') (c.row['amount_minor'], c.row['source']),
    ];
    expect(balances(money, moved), [(150000, 'worked_out')]);
    expect(balances(moved, undone), [(100000, 'worked_out')]);
  });
}
