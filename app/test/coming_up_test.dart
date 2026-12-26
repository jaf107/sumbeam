import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/look/icons.dart';
import 'package:sumbeam/made_up/december.dart';
import 'package:sumbeam/money/changes.dart';
import 'package:sumbeam/money/coming_up.dart';
import 'package:sumbeam/money/days.dart';
import 'package:sumbeam/money/entry.dart';
import 'package:sumbeam/money/expected.dart';
import 'package:sumbeam/money/found_monthly.dart';
import 'package:sumbeam/money/monthly.dart';
import 'package:sumbeam/money/monthly_bill.dart';
import 'package:sumbeam/money/my_money.dart';
import 'package:sumbeam/money/plan_changes.dart';
import 'package:sumbeam/money/question.dart';
import 'package:sumbeam/money/taka.dart';

import 'support.dart';

/// December, but opened on another day.
MyMoney _on(DateTime today, {List<Question> questions = const [], List<Entry>? entries}) => MyMoney(
  today: today,
  accounts: december.accounts,
  entries: entries ?? december.entries,
  investments: december.investments,
  bills: december.bills,
  expected: december.expected,
  questions: questions,
);

Entry _paid(DateTime day, int amount, {String name = 'Electricity', EntryKind kind = EntryKind.spent}) => Entry(
  id: '$day$name',
  kind: kind,
  day: day,
  name: name,
  category: 'Bills',
  amount: taka(amount),
  account: 'BRAC Bank',
);

Future<void> _type(WidgetTester tester, String digits) async {
  for (final digit in digits.split('')) {
    await tap(tester, digit);
  }
}

Future<void> _openComingUp(WidgetTester tester) => tap(tester, 'Coming up. See all');

void main() {
  setUpAll(loadFonts);

  group('days that come every month', () {
    test('the next one is after the day, not on it', () {
      expect(nextMonthly(5, after: day(2026, 12, 4)), day(2026, 12, 5));
      expect(nextMonthly(5, after: day(2026, 12, 5)), day(2027, 1, 5));
    });

    test('the 31st is the last day of a short month, and comes back after it', () {
      final february = nextMonthly(31, after: day(2027, 1, 31));
      expect(february, day(2027, 2, 28));
      expect(nextMonthly(31, after: february), day(2027, 3, 31));
    });

    test('names of the days', () {
      expect([1, 2, 3, 4, 11, 12, 13, 21, 22, 23, 31].map(ordinal), [
        '1st', '2nd', '3rd', '4th', '11th', '12th', '13th', '21st', '22nd', '23rd', '31st', //
      ]);
    });
  });

  group('what is still to come', () {
    test('puts bills, cards, investments and expected money together', () {
      expect(december.comingUp.map((c) => '${c.day.shortName} ${c.name}'), [
        '1 Jan House rent',
        '1 Jan IDLC mutual fund',
        '3 Jan Internet',
        '5 Jan BRAC card bill',
        '5 Jan Salary',
        '12 Jan EBL card bill',
        '15 Feb iHarvst',
      ]);
    });

    test('a paid bill is done for this month, and can be taken back', () {
      final rent = december.bills.first;
      final paid = december.withBill(rent.done('Already paid'));
      expect(paid.goingOut.map((c) => c.name), isNot(contains('House rent')));
      expect(paid.bills.first.isDone(december.today), isTrue);
      expect(paid.withBill(paid.bills.first.notDone()).comingUp.first.day, day(2027, 1, 1));
      // The next month it is due again.
      expect(_on(day(2027, 1, 2)).withBill(paid.bills.first).goingOut.last.day, day(2027, 2, 1));
    });

    test('a bill and money are late from the day after', () {
      final later = _on(day(2027, 1, 7));
      expect(later.goingOut.first.late, '6 days late');
      expect(later.daysLate(later.salary!), 2);
      expect(later.lateToAsk.map((e) => e.name), ['Salary']);
      expect(later.notYet(later.salary!).lateToAsk, isEmpty);
      expect(december.lateToAsk, isEmpty);
    });

    test('money expected some time in a month is late only after that month', () {
      final rough = Expected(name: 'Refund', when: When(day(2026, 12, 31), isRough: true), into: 'Cash');
      expect(december.daysLate(rough), 0);
      expect(_on(day(2027, 1, 1)).daysLate(rough), 1);
      expect(rough.when!.inSentence(december.today), 'some time in December');
    });

    test('nothing is late while the Inbox asks about it', () {
      const question = Question(
        id: 'salary',
        title: 'Is this your salary?',
        detail: '',
        seen: [],
        answers: [
          Answer('Yes', settles: Expected.salary),
          Answer('No'),
        ],
      );
      final later = _on(day(2027, 1, 7), questions: const [question]);
      expect(later.daysLate(later.salary!), 0);
      expect(later.lateToAsk, isEmpty);
    });
  });

  group('when it arrives', () {
    test('a salary is income, and the next one is expected', () {
      final after = december.withArrived(december.salary!, taka(95000));
      expect(after.have, december.have + taka(95000));
      expect(after.entries.last.kind, EntryKind.income);
      expect(after.salary!.when!.day, day(2027, 2, 5));
    });

    test('a salary that comes late once keeps its day', () {
      final late = december.salary!.copyWith(when: When(day(2027, 1, 10)));
      expect(late.nextMonth.when!.day, day(2027, 2, 5));
    });

    test('money expected once is gone afterwards', () {
      const refund = Expected(name: 'Refund', into: 'Cash');
      final after = december.withExpected(refund).withArrived(refund, taka(500));
      expect(after.expectedCalled('Refund'), isNull);
    });

    test('of a payout, only the profit is income', () {
      final farm = december.investments.last;
      final after = december.withPayout(farm, taka(46000), into: 'BRAC Bank');
      final added = after.entries.skip(december.entries.length).toList();
      expect(added.map((e) => (e.kind, e.amount)), [(EntryKind.moved, taka(40000)), (EntryKind.income, taka(6000))]);
      expect(after.have, december.have + taka(46000));
      expect(after.invested, december.invested - taka(40000));
      expect(after.expectedCalled('iHarvst'), isNull);
    });

    test('a part of a payout leaves the rest in, and the end adds it all up', () {
      final farm = december.investments.last;
      final part = december.withPayout(farm, taka(15000), into: 'BRAC Bank', isAll: false);
      expect(part.investments.last.putIn, taka(25000));
      expect(part.expectedCalled('iHarvst')!.amount, taka(31000));
      final all = part.withPayout(part.investments.last, taka(31000), into: 'BRAC Bank').investments.last;
      expect((all.putIn, all.paidOut, all.gain), (taka(40000), taka(46000), taka(6000)));
    });

    test('an Inbox answer settles it, and taking the answer back undoes that', () {
      final question = Question(
        id: 'q',
        title: '',
        detail: '',
        seen: const [],
        answers: [
          Answer(
            'Yes',
            adds: [_paid(december.today, 95000, name: 'Salary', kind: EntryKind.income)],
            settles: 'Salary',
          ),
          const Answer('Yes, rent', settles: 'House rent'),
        ],
      );
      final money = _on(december.today, questions: [question]);
      final salary = money.withAnswer('q', question.answers.first);
      expect(salary.salary!.when!.day, day(2027, 2, 5));
      expect(salary.withoutAnswer('q').salary!.when!.day, day(2027, 1, 5));
      final rent = money.withAnswer('q', question.answers.last);
      expect(rent.bills.first.isDone(money.today), isTrue);
      expect(rent.withoutAnswer('q').bills.first.isDone(money.today), isFalse);
    });
  });

  group('payments that repeat', () {
    final three = [_paid(day(2026, 10, 5), 2120), _paid(day(2026, 11, 4), 1850), _paid(day(2026, 12, 5), 2000)];

    test('three months in a row look like a bill', () {
      final found = _on(december.today, entries: three).foundBills.single;
      expect((found.name, found.amount, found.bill.nextOn), ('Electricity', taka(2000), day(2027, 1, 5)));
    });

    test('a shop visited more often, very different amounts or two months do not', () {
      expect(_on(december.today, entries: [...three, _paid(day(2026, 12, 9), 2000)]).foundBills, isEmpty);
      expect(_on(december.today, entries: [...three.skip(1), _paid(day(2026, 10, 5), 9000)]).foundBills, isEmpty);
      expect(_on(december.today, entries: three.skip(1).toList()).foundBills, isEmpty);
    });

    test('one the person knows or refused is not asked again', () {
      final money = _on(december.today, entries: three);
      expect(money.withBill(money.foundBills.single.bill).foundBills, isEmpty);
      expect(money.notMonthly('Electricity').foundBills, isEmpty);
    });
  });

  testWidgets('a bill is added, skipped and removed', (tester) async {
    await openApp(tester);
    await _openComingUp(tester);
    await tap(tester, RegExp('^Add a monthly bill'));
    await tester.enterText(find.byType(EditableText), 'Tuition fee');
    await tester.pumpAndSettle();
    await tap(tester, RegExp('^Due on day'));
    await tap(tester, 'Day 28');
    await tap(tester, 'Next, the amount');
    await _type(tester, '6000');
    await tap(tester, 'Save');
    expect(button(RegExp('^Tuition fee, 28 December, every month')), findsOneWidget);
    await tap(tester, RegExp('^Tuition fee, 28'));
    await tap(tester, 'Skip it this month');
    expect(button(RegExp('^Tuition fee, Skipped')), findsOneWidget);
    await tap(tester, RegExp('^Tuition fee, Skipped'));
    await tap(tester, 'It isn’t monthly any more');
    expect(button(RegExp('^Tuition fee,')), findsNothing);
  });

  testWidgets('expected money is added without an amount, then it arrives', (tester) async {
    await openApp(tester);
    await _openComingUp(tester);
    await tap(tester, RegExp('^Add money you expect'));
    await tester.enterText(find.byType(EditableText), 'Website work');
    await tester.pumpAndSettle();
    await tap(tester, RegExp('^When,'));
    await tap(tester, 'January');
    await tap(tester, 'Any time in January');
    await tap(tester, 'Next, the amount');
    await tap(tester, 'I’m not sure');
    await tap(tester, RegExp('^Website work, Some time in January, Not sure'));
    await tap(tester, 'It arrived');
    await _type(tester, '12000');
    await tap(tester, 'Save');
    expect(words('Not expected any more'), findsOneWidget);
    await tap(tester, 'Back');
    expect(button(RegExp('^Website work, Today, income, ৳12,000')), findsOneWidget);
  });

  testWidgets('a different salary can count from now on', (tester) async {
    await openApp(tester);
    await _openComingUp(tester);
    await tap(tester, RegExp('^Salary'));
    await tap(tester, 'It arrived');
    for (var i = 0; i < 5; i++) {
      await tap(tester, 'Erase');
    }
    await _type(tester, '98000');
    await tap(tester, 'Save');
    await tap(tester, 'Yes, from now on');
    expect(words('৳98,000'), findsWidgets);
    expect(button(RegExp('^When, 5 February, every month')), findsOneWidget);
  });

  testWidgets('late money asks in the Inbox what happened', (tester) async {
    await openApp(tester, data: _on(day(2027, 1, 7)));
    await tap(tester, RegExp('^Inbox'));
    await scrollTo(tester, find.text('Has your salary come?'));
    await tap(tester, 'Something changed');
    await tap(tester, 'There’s a new date');
    await tap(tester, 'January');
    await tap(tester, '10 January');
    expect(find.text('Has your salary come?'), findsNothing);
  });

  testWidgets('someone new says when the salary comes', (tester) async {
    final entries = [
      _paid(day(2026, 10, 5), 2120),
      _paid(day(2026, 11, 4), 1850),
      _paid(day(2026, 12, 5), 2000),
      _paid(day(2026, 11, 5), 95000, name: 'Salary', kind: EntryKind.income),
      _paid(day(2026, 12, 5), 95000, name: 'Salary', kind: EntryKind.income),
    ];
    await openApp(
      tester,
      data: MyMoney(today: december.today, accounts: december.accounts, entries: entries),
    );
    await tap(tester, RegExp('^Add your salary day and bills'));
    await tap(tester, 'Yes, the 5th');
    await tap(tester, RegExp('^Electricity'));
    await tap(tester, 'Done');
    expect(button(RegExp('^Add your salary day')), findsNothing);
    expect(button(RegExp('^Salary, 5 January')), findsOneWidget);
    expect(button(RegExp('^Electricity, 5 January')), findsOneWidget);
  });

  testWidgets('an investment pays a part, then the rest', (tester) async {
    await openApp(tester);
    await _openComingUp(tester);
    await tap(tester, RegExp('^iHarvst'));
    await tap(tester, 'It arrived');
    await _type(tester, '15000');
    await tap(tester, 'Save');
    await tap(tester, 'Yes, this is a part');
    expect(words('৳31,000'), findsWidgets);
    await tap(tester, 'It arrived');
    await _type(tester, '31000');
    await tap(tester, 'Save');
    await tap(tester, 'Back');
    expect(button(RegExp('^iHarvst profit, Today, income, ৳6,000')), findsOneWidget);
  });

  testWidgets('every page fits every window', (tester) async {
    final late = _on(day(2027, 3, 7)).withBill(
      MonthlyBill(
        name: 'Apartment service charge and parking',
        amount: taka(987654321),
        date: 31,
        icon: AppIcon.home,
        doneUntil: day(2027, 3, 31),
        doneBecause: 'Skipped',
      ),
    );
    for (final (size, text) in windows) {
      await openApp(tester, data: late, size: size, textScale: text);
      await _openComingUp(tester);
      await scrollTo(tester, button(RegExp('^Salary')));
      await tap(tester, RegExp('^Salary'));
      await scrollTo(tester, button(RegExp('^When')));
      await tap(tester, RegExp('^When'));
      await tap(tester, 'Back');
      await tap(tester, 'Back');
      await scrollTo(tester, button(RegExp('^iHarvst')));
      await tap(tester, RegExp('^iHarvst'));
      await tap(tester, 'Something changed');
      await tap(tester, 'There’s a new date');
      await tap(tester, 'Later');
      await tap(tester, 'May 2028');
      await tap(tester, '20 May');
      await tester.pumpWidget(const SizedBox());
    }
  });
}
