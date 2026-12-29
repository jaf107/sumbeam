import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/loading/read_money.dart';
import 'package:sumbeam/loading/rows.dart';
import 'package:sumbeam/money/account.dart';
import 'package:sumbeam/money/changes.dart';
import 'package:sumbeam/money/days.dart';
import 'package:sumbeam/money/my_money.dart';
import 'package:sumbeam/saving/changes_between.dart';
import 'package:sumbeam/saving/saved.dart';

/// A card bill that came by email without a due day (CC4). Everything here is invented.
Tables _tables(List<Row> bills) => Tables({
  'accounts': [
    {'id': 'card', 'name': 'Card', 'type': 'card', 'status': 'open'},
  ],
  'card_bills': bills,
  'questions': [
    {
      'id': 'q',
      'key': 'bill_due:card',
      'type': 'bill_due',
      'detail': {'card': 'card', 'billed_on': '2026-12-10', 'amount_minor': 400000, 'currency': 'BDT'},
    },
  ],
});

MyMoney _money(List<Row> bills) => readMoney(_tables(bills), today: day(2026, 12, 12));

Row _bill(String billedOn, {String? dueOn}) => {
  'card_id': 'card',
  'currency': 'BDT',
  'billed_on': billedOn,
  'due_on': dueOn,
  'amount_minor': 400000,
  'minimum_minor': 20000,
  'came_by': dueOn == null ? 'email' : 'person',
};

void main() {
  test('a bill without a due day asks once, and shows its own day until then', () {
    final money = _money([_bill('2026-12-10')]);
    expect(money.questions.single.title, 'When is your Card bill due?');
    expect(money.questions.single.answers.map((a) => a.name), ['Pick the day', 'Not sure']);
    expect(money.accountCalled('Card')!.bill!.dueOn, day(2026, 12, 10));
  });

  test('after one bill has a due day, the next one is due on the same day and nothing is asked', () {
    final money = _money([_bill('2026-12-10'), _bill('2026-11-10', dueOn: '2026-11-28')]);
    expect(money.questions, isEmpty);
    expect(money.accountCalled('Card')!.bill!.dueOn, day(2026, 12, 28));
  });

  test('the picked day makes the bill the person’s, and keeps its amount and minimum', () {
    final bill = _money([_bill('2026-12-10')]).withBillDue('Card', day(2026, 12, 28)).accountCalled('Card')!.bill!;
    expect((bill.dueOn, bill.amount, bill.minimum, bill.from), (day(2026, 12, 28), 400000, 20000, BillFrom.person));
  });

  test('Undo of the picked day puts the email’s bill back, on screen and in what is saved', () {
    final tables = _tables([
      {..._bill('2026-12-10'), 'card_id': 'card'},
    ]);
    final money = readMoney(tables, today: day(2026, 12, 12));
    final question = money.questions.single;
    final answered = money.withAnswer(question.id, question.answers.first.withDueOn(day(2026, 12, 28)));
    expect(answered.accountCalled('Card')!.bill!.from, BillFrom.person);

    final undone = answered.withoutAnswer(question.id);
    final bill = undone.accountCalled('Card')!.bill!;
    expect((bill.from, bill.dueOn, bill.isDueGuessed, bill.minimum), (BillFrom.email, day(2026, 12, 10), true, 20000));
    final saved = changesBetween(answered, undone, Saved.from(tables, answered), now: DateTime.utc(2026, 12, 12));
    final row = saved.where((c) => c.table == 'card_bills').single.row;
    expect((row['came_by'], row['due_on'], row['billed_on']), ('email', null, '2026-12-10'));
  });
}
