import 'package:flutter/widgets.dart' hide Row;
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/inbox/todo_card.dart';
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
import 'package:sumbeam/shared/tap_area.dart';
import 'package:sumbeam/shared/tick_box.dart';

import 'support.dart';

/// Everything here is invented.
Entry _entry(String id, EntryKind kind, int amount, {String name = 'Sample Friend', int date = 10, Loan? loan}) =>
    Entry(
      id: id,
      kind: kind,
      day: day(2026, 12, date),
      name: name,
      category: kind == EntryKind.income ? 'Income' : 'Food',
      amount: taka(amount),
      account: 'Bank',
      source: EntrySource.sms,
      loan: loan,
    );

MyMoney _money(List<Entry> entries) => MyMoney(today: day(2026, 12, 25), accounts: const [], entries: entries);

/// The rows the server sends for [entries], with a bank account. [more] adds columns to each by its id.
Tables _tables(List<Row> entries) => Tables({
  'accounts': [
    {'id': 'bank', 'name': 'Bank', 'type': 'bank', 'status': 'open'},
  ],
  'shown_entries': entries,
  'categories': [
    {'id': 'f', 'name': 'Food'},
  ],
  'shops': [
    {'name': 'SAMPLE FRIEND', 'category_id': 'f'},
  ],
});

Row _row(String id, String kind, int amount, {int date = 10, String? label, List<String> changed = const []}) => {
  'id': id,
  'key': 'key-$id',
  'kind': kind,
  'from_account': kind == 'spend' ? 'bank' : null,
  'to_account': kind == 'spend' ? null : 'bank',
  'amount_minor': taka(amount),
  'currency': 'BDT',
  'happened_at': '2026-12-${date}T08:00:00Z',
  'party': 'SAMPLE FRIEND',
  'source': 'message',
  'label': label,
  'changed': changed,
};

/// Scrolls the page down until [finder] is built and in sight.
Future<void> _dragTo(WidgetTester tester, Finder finder) async {
  final page = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).last;
  for (var i = 0; i < 30 && finder.evaluate().isEmpty; i++) {
    await tester.drag(page, const Offset(0, -150), warnIfMissed: false);
    await tester.pumpAndSettle();
  }
  await Scrollable.ensureVisible(tester.element(finder.first), alignment: 0.5);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadFonts);
  test('a loan and its return count as neither spending nor income, and what is owed shows apart', () {
    final money = _money([
      _entry('lent', EntryKind.spent, 5000, loan: Loan.lent),
      _entry('borrowed', EntryKind.income, 3000, loan: Loan.borrowed),
      _entry('repaid', EntryKind.spent, 1000, date: 12, loan: Loan.borrowed),
      _entry('lunch', EntryKind.spent, 400),
      _entry('pay', EntryKind.income, 20000),
    ]);
    expect([for (final e in money.counted) e.id], ['lunch', 'pay']);
    final month = MonthNumbers(money).total;
    expect((month.spent, month.income), (taka(400), taka(20000)));
    // Repaying isn't linked yet, so it doesn't count either, and the loan stays whole until it is.
    expect((money.owedToYou, money.youOwe), (taka(5000), taka(3000)));
    expect(money.entries.first.loanNote, 'Lent, not spending');
  });

  test('paybacks in parts take less off each time, never below nothing', () {
    final loan = _entry('lent', EntryKind.spent, 5000, loan: Loan.lent);
    var money = _money([
      loan,
      _entry('first', EntryKind.income, 2000, date: 15),
      _entry('second', EntryKind.income, 4000, date: 20),
      _entry('before', EntryKind.income, 100, date: 9),
    ]);
    expect([for (final e in money.paybacksFor(loan)) e.id], ['second', 'first'], reason: 'not money from before');
    Entry find(String id) => money.entries.firstWhere((e) => e.id == id);
    money = money.withPayback(find('lent'), find('first'));
    expect((money.owedToYou, find('first').loan, find('lent').amount), (taka(3000), Loan.lent, taka(5000)));
    money = money.withPayback(find('lent'), find('second'));
    expect((money.owedToYou, find('lent').paidBack), (0, taka(5000)));
    expect(money.counted.where((e) => e.kind == EntryKind.income), [find('before')]);
  });

  test('the Inbox asks only about money from the same person that fits what is owed', () {
    final loan = _entry('lent', EntryKind.spent, 5000, name: 'SAMPLE FRIEND', loan: Loan.lent);
    final asked = paybackQuestions(
      [
        loan,
        _entry('same', EntryKind.income, 2000, name: 'Sample  Friend', date: 15),
        _entry('other person', EntryKind.income, 2000, name: 'Someone Else', date: 15),
        _entry('too much', EntryKind.income, 6000, name: 'Sample Friend', date: 15),
        _entry('too early', EntryKind.income, 2000, name: 'Sample Friend', date: 9),
        _entry('said no', EntryKind.income, 1000, name: 'Sample Friend', date: 16),
      ],
      decided: {'said no'},
    );
    expect([for (final q in asked) q.id], ['payback:same']);
    expect(asked.single.title, 'Is Sample Friend paying back?');
    expect([for (final a in asked.single.answers) a.name], ['Yes, paid back', 'No, new money']);
  });

  test('“Yes, paid back” takes it off what is owed, “No, new money” counts it, and Undo puts it back', () {
    final question = withLoan.questions.last;
    expect(withLoan.entries.where((e) => e.id == fromFriend.id), isEmpty, reason: 'it waits for the answer');
    final yes = withLoan.withAnswer(question.id, question.answers.first);
    expect(yes.owedToYou, taka(3000));
    expect(yes.entries.firstWhere((e) => e.id == fromFriend.id).loan, Loan.lent);
    expect(yes.counted.where((e) => e.id == fromFriend.id), isEmpty);
    final no = withLoan.withAnswer(question.id, question.answers.last);
    expect(no.owedToYou, taka(5000));
    expect(no.counted.where((e) => e.id == fromFriend.id), hasLength(1));
    final undone = yes.withoutAnswer(question.id);
    expect((undone.owedToYou, undone.entries.length), (taka(5000), withLoan.entries.length));
  });

  test('the answers are saved as the person’s own label, so a rebuild keeps them, and “No” isn’t asked again', () {
    final tables = _tables([
      _row('lent', 'spend', 5000, label: 'lent', changed: ['label']),
      _row('back', 'money_in', 2000, date: 15),
    ]);
    final money = readMoney(tables, today: day(2026, 12, 25));
    expect(money.entries.single.loan, Loan.lent);
    final question = money.questions.single;
    Map<String, Object?> correction(int answer, String id) {
      final next = money.withAnswer(question.id, question.answers[answer]);
      final changes = changesBetween(money, next, Saved.from(tables, money), now: DateTime.utc(2026, 12, 25));
      expect(changes.where((c) => c.table == 'questions'), isEmpty, reason: 'the server doesn’t know this question');
      return changes.firstWhere((c) => c.table == 'corrections' && c.row['entry_id'] == id).row;
    }

    expect(correction(0, 'back'), containsPair('label', 'lent'));
    expect(correction(0, 'lent'), containsPair('paid_back_minor', taka(2000)));
    expect(correction(1, 'back'), containsPair('label', 'other'));
    expect(correction(1, 'back')['changed'], contains('label'));

    final saidNo = readMoney(
      _tables([
        _row('lent', 'spend', 5000, label: 'lent', changed: ['label']),
        _row('back', 'money_in', 2000, date: 15, label: 'other', changed: ['label']),
      ]),
      today: day(2026, 12, 25),
    );
    expect(saidNo.questions, isEmpty);
    expect(saidNo.counted.where((e) => e.id == 'back'), hasLength(1));
  });

  test('a loan typed without internet is kept on this phone with its mark', () {
    final typed = _entry('typed', EntryKind.income, 700, loan: Loan.borrowed).copyWith(source: EntrySource.typed);
    expect(EntryText.fromKept(typed.toKept()).loan, Loan.borrowed);
    expect(typed.copyWith(note: 'x').loan, Loan.borrowed);
    expect(typed.copyWith(loan: null).loan, isNull);
  });

  test('marking several in Activity makes money out lent and money in borrowed, and leaves moves alone', () {
    final money = _money([
      _entry('out', EntryKind.spent, 100),
      _entry('in', EntryKind.income, 200),
      _entry('move', EntryKind.moved, 300),
    ]);
    final lent = money.withLoanFor(money.entries, Loan.lent);
    expect([for (final e in lent.entries) e.loan], [Loan.lent, null, null]);
    final borrowed = money.withLoanFor(money.entries, Loan.borrowed);
    expect([for (final e in borrowed.entries) e.loan], [null, Loan.borrowed, null]);
  });

  testWidgets('Months shows what the friend still owes after a part payback in the Inbox', (tester) async {
    await openApp(tester, data: withLoan);
    await tap(tester, RegExp('^Inbox'));
    // Only in the loan's card: the payback card from an invented friend has a "Yes, paid back" too.
    final loanCard = find.ancestor(of: find.textContaining('Sample Friend'), matching: find.byType(TodoCard));
    final yes = find.descendant(
      of: loanCard,
      matching: find.byWidgetPredicate((w) => w is TapArea && w.label.startsWith('Yes, paid back')),
    );
    await _dragTo(tester, yes);
    await tester.tap(yes);
    await tester.pumpAndSettle();
    expect(find.text('৳3,000 still owed'), findsOneWidget);
    await backToTabs(tester);
    await tester.tap(button('Activity').hitTestable().last);
    await tester.pumpAndSettle();
    await tap(tester, 'Look back at other months');
    await _dragTo(tester, button(RegExp('^Owed to you')));
    expect(button(RegExp(r'^Owed to you.*৳3,000')), findsOneWidget);
    expect(button(RegExp(r'^You owe.*৳0')), findsOneWidget);
  });

  testWidgets('Select marks picked money out as lent', (tester) async {
    await openApp(tester);
    await tap(tester, 'Activity');
    await tap(tester, 'Select');
    await tester.tap(find.ancestor(of: find.byType(TickBox).first, matching: find.byType(TapArea)).first);
    await tester.pumpAndSettle();
    await tester.tap(button(RegExp('^Lent')));
    await tester.pumpAndSettle();
    expect(find.text('1 entry lent'), findsOneWidget);
    expect(button(RegExp(r'^Pathao, Lent, not spending')), findsOneWidget);
  });
}
