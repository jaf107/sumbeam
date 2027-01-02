import 'package:flutter/widgets.dart' hide Row;
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/activity/label_page.dart';
import 'package:sumbeam/loading/read_money.dart';
import 'package:sumbeam/loading/rows.dart';
import 'package:sumbeam/money/changes.dart';
import 'package:sumbeam/money/days.dart';
import 'package:sumbeam/money/entry.dart';
import 'package:sumbeam/money/halal.dart';
import 'package:sumbeam/money/loans.dart';
import 'package:sumbeam/money/my_money.dart';
import 'package:sumbeam/money/taka.dart';
import 'package:sumbeam/months/month_numbers.dart';
import 'package:sumbeam/saving/changes_between.dart';
import 'package:sumbeam/saving/entry_text.dart';
import 'package:sumbeam/saving/saved.dart';

import 'support.dart';

/// Everything here is invented.
Entry _entry(String id, EntryKind kind, int amount, {String name = 'Sample Office', int date = 10, Loan? loan}) =>
    Entry(
      id: id,
      kind: kind,
      day: day(2026, 12, date),
      name: name,
      category: kind == EntryKind.income ? 'Income' : 'Travel',
      amount: taka(amount),
      account: 'Bank',
      source: EntrySource.sms,
      loan: loan,
    );

Entry _cost(String id, int amount, {int date = 10}) =>
    _entry(id, EntryKind.spent, amount, name: 'Sample Hotel', date: date, loan: Loan.work);

MyMoney _money(List<Entry> entries) => MyMoney(today: day(2026, 12, 25), accounts: const [], entries: entries);

Row _row(String id, String kind, int amount, {int date = 10, String? label, int paidBack = 0}) => {
  'id': id,
  'key': 'key-$id',
  'kind': kind,
  'from_account': kind == 'spend' ? 'bank' : null,
  'to_account': kind == 'spend' ? null : 'bank',
  'amount_minor': taka(amount),
  'currency': 'BDT',
  'happened_at': '2026-12-${date}T08:00:00Z',
  'party': kind == 'spend' ? 'SAMPLE HOTEL' : 'SAMPLE OFFICE',
  'source': 'message',
  'label': label,
  'paid_back_minor': taka(paidBack),
  'changed': label == null ? <String>[] : ['label'],
};

Tables _tables(List<Row> entries) => Tables({
  'accounts': [
    {'id': 'bank', 'name': 'Bank', 'type': 'bank', 'status': 'open'},
  ],
  'shown_entries': entries,
  'categories': [
    {'id': 't', 'name': 'Travel'},
  ],
});

void main() {
  setUpAll(loadFonts);

  test(
    'a work cost and the office’s payment count as neither spending nor income, and show as what the office owes',
    () {
      final money = _money([
        _cost('hotel', 3450),
        _entry('back', EntryKind.income, 1000, date: 12, loan: Loan.work),
        _entry('lunch', EntryKind.spent, 400, name: 'Sample Cafe'),
      ]);
      expect([for (final e in money.counted) e.id], ['lunch']);
      final month = MonthNumbers(money).total;
      expect((month.spent, month.income), (taka(400), 0));
      expect((money.officeOwes, money.owedToYou), (taka(3450), 0));
      expect([for (final e in money.entries) e.loanNote], ['Work', 'Paid back by office', null]);
    },
  );

  test('one payment from the office fills its costs from oldest to newest, never more than is owed', () {
    var money = _money([
      _cost('newer', 2000, date: 12),
      _cost('older', 1000, date: 5),
      _cost('later', 500, date: 20),
      _entry('pay', EntryKind.income, 2500, date: 15),
      _entry('too much', EntryKind.income, 9000, date: 15),
    ]);
    Entry find(String id) => money.entries.firstWhere((e) => e.id == id);
    expect([for (final e in money.paybacksFor(find('newer'))) e.id], ['pay'], reason: 'extra money would be lost');
    money = money.withPayback(find('newer'), find('pay'));
    expect((find('newer').paidBack, find('older').paidBack, find('later').paidBack), (taka(2000), taka(500), 0));
    expect(money.officeOwes, taka(1000));
  });

  test('the Inbox asks about money in up to what the office owes, and a loan’s question comes first', () {
    final asked = paybackQuestions(
      [
        _cost('older', 1000, date: 5),
        _cost('newer', 2000, date: 12),
        _entry('lent', EntryKind.spent, 800, name: 'Sample Friend', date: 6, loan: Loan.lent),
        _entry('all', EntryKind.income, 3000, date: 15),
        _entry('too much', EntryKind.income, 3001, date: 15),
        _entry('before the newer', EntryKind.income, 1500, date: 8),
        _entry('friend', EntryKind.income, 800, name: 'Sample Friend', date: 15),
        _entry('said no', EntryKind.income, 500, date: 16),
      ],
      decided: {'said no'},
    );
    expect([for (final q in asked) q.id], ['payback:all', 'payback:friend']);
    final office = asked.first;
    expect((office.title, office.short), ('Is the office paying back?', 'Office paying back?'));
    expect([for (final seen in office.related) seen.name], ['Sample Hotel', 'Sample Hotel']);
    expect(asked.last.title, 'Is Sample Friend paying back?');
  });

  test('income the person gave a kind, such as Salary, isn’t asked about, and keeps counting', () {
    final cost = _row('hotel', 'spend', 3000, label: 'work');
    Row income(String party, List<String> changed) => {
      ..._row('in', 'money_in', 2000, date: 15),
      'party': party,
      'changed': changed,
    };
    final asked = readMoney(_tables([cost, income('SAMPLE OFFICE', [])]), today: day(2026, 12, 25));
    expect(asked.questions.single.title, 'Is the office paying back?');
    for (final kind in ['Salary', 'Gift']) {
      final money = readMoney(
        _tables([
          cost,
          income(kind, ['party']),
        ]),
        today: day(2026, 12, 25),
      );
      expect(money.questions, isEmpty, reason: kind);
      expect([for (final e in money.counted) e.id], ['in'], reason: kind);
    }
    final renamed = readMoney(
      _tables([
        cost,
        income('Sample Firm', ['party']),
      ]),
      today: day(2026, 12, 25),
    );
    expect(renamed.questions, hasLength(1), reason: 'a name alone says nothing about what it was');
  });

  test('a label’s total leaves out work costs, loans and what came back of them', () {
    final money = _money([
      _cost('hotel', 3450),
      _entry('back', EntryKind.income, 1000, date: 12, loan: Loan.work),
      _entry('lent', EntryKind.spent, 700, loan: Loan.lent),
      _entry('lunch', EntryKind.spent, 400, name: 'Sample Cafe'),
      _entry('refund', EntryKind.income, 50),
    ]);
    final labelled = money.withLabelFor(money.entries, 'Sample trip');
    expect(labelled.withLabel('Sample trip'), hasLength(5));
    expect(labelled.labelTotal('Sample trip'), taka(350));
  });

  test('“Yes, paid back” takes one payment off several costs, and Undo puts all of them back', () {
    final money = _money([_cost('older', 1000, date: 5), _cost('newer', 2000, date: 12)]);
    final pay = _entry('pay', EntryKind.income, 3000, date: 15);
    final question = paybackQuestions([...money.entries, pay]).single;
    final withQuestion = money.copyWith(questions: [question]);
    final yes = withQuestion.withAnswer(question.id, question.answers.first);
    expect(yes.officeOwes, 0);
    expect(yes.counted, isEmpty);
    expect(question.answers.first.done, 'All paid back');
    final no = withQuestion.withAnswer(question.id, question.answers.last);
    expect(no.officeOwes, taka(3000));
    expect([for (final e in no.counted) e.id], ['pay']);
    final undone = yes.withoutAnswer(question.id);
    expect((undone.officeOwes, undone.entries.length), (taka(3000), 2));
  });

  test('the mark and the answer are saved as the person’s own label, so a rebuild keeps them', () {
    final tables = _tables([_row('hotel', 'spend', 3450, label: 'work'), _row('back', 'money_in', 3450, date: 15)]);
    final money = readMoney(tables, today: day(2026, 12, 25));
    expect(money.entries.single.loan, Loan.work);
    final question = money.questions.single;
    final next = money.withAnswer(question.id, question.answers.first);
    final changes = changesBetween(money, next, Saved.from(tables, money), now: DateTime.utc(2026, 12, 25));
    Map<String, Object?> correction(String id) =>
        changes.firstWhere((c) => c.table == 'corrections' && c.row['entry_id'] == id).row;
    expect(correction('back'), containsPair('label', 'work'));
    expect(correction('hotel'), containsPair('paid_back_minor', taka(3450)));

    final rebuilt = readMoney(
      _tables([
        _row('hotel', 'spend', 3450, label: 'work', paidBack: 3450),
        _row('back', 'money_in', 3450, date: 15, label: 'work'),
      ]),
      today: day(2026, 12, 25),
    );
    expect(rebuilt.questions, isEmpty);
    expect((rebuilt.officeOwes, rebuilt.counted.length), (0, 0));
    final typed = _cost('typed', 700).copyWith(source: EntrySource.typed);
    expect(EntryText.fromKept(typed.toKept()).loan, Loan.work);
  });

  test('“Office won’t pay the rest” counts only the unpaid part, on the cost’s own day', () {
    var money = _money([_cost('hotel', 3450, date: 5), _entry('pay', EntryKind.income, 3000, date: 15)]);
    Entry find(String id) => money.entries.firstWhere((e) => e.id == id);
    money = money.withPayback(find('hotel'), find('pay'));
    money = money.withRestSpent(find('hotel'));
    expect(money.officeOwes, 0);
    expect([for (final e in money.counted) (e.id, e.amount, e.day)], [('hotel', taka(450), day(2026, 12, 5))]);
  });

  testWidgets('marking an entry as a work cost puts it under “Office owes” in Months', (tester) async {
    await openApp(tester);
    await tap(tester, 'Activity');
    await tap(tester, RegExp('^Shwapno, Food, ৳1,860'));
    await tap(tester, 'Work cost');
    expect(find.text('Not counted as spending. Shows under “Office owes”.'), findsOneWidget);
    await backToTabs(tester);
    await tester.tap(button('Activity').hitTestable().last);
    await tester.pumpAndSettle();
    await tap(tester, 'Look back at other months');
    final owes = button(RegExp(r'^Office owes.*৳1,860'));
    final page = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).last;
    for (var i = 0; i < 30 && owes.evaluate().isEmpty; i++) {
      await tester.drag(page, const Offset(0, -150), warnIfMissed: false);
      await tester.pumpAndSettle();
    }
    expect(owes, findsOneWidget);
    expect(find.text('Owed'), findsOneWidget);
  });
}
