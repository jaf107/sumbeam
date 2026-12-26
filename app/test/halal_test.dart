import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/activity/activity_days.dart';
import 'package:sumbeam/home/home_choice.dart';
import 'package:sumbeam/home/home_numbers.dart';
import 'package:sumbeam/look/looks.dart';
import 'package:sumbeam/made_up/december.dart';
import 'package:sumbeam/money/changes.dart';
import 'package:sumbeam/money/entry.dart';
import 'package:sumbeam/money/found_monthly.dart';
import 'package:sumbeam/money/halal.dart';
import 'package:sumbeam/money/my_money.dart';
import 'package:sumbeam/money/taka.dart';
import 'package:sumbeam/months/month_numbers.dart';
import 'package:sumbeam/settings/entries_file.dart';
import 'package:sumbeam/settings/settings.dart';

import 'support.dart';

MyMoney _with(InterestIs? choice) => december.copyWith(settings: december.settings.copyWith(interestIs: choice));
final _halal = _with(InterestIs.givenAway);

int _incomeOnHome(MyMoney money) => HomeNumbers(money, const HomeChoice(view: MoneyView.income)).total;
int _incomeInMonths(MyMoney money) => MonthNumbers(money).total.income;
int _incomeInActivity(MyMoney money) =>
    daysFor(money, const ActivityChoice()).where((d) => d.day.month == 12).fold(0, (sum, d) => sum + d.income);

void _expectIncome(MyMoney money, int amount) {
  expect(_incomeOnHome(money), taka(amount), reason: 'Home');
  expect(_incomeInMonths(money), taka(amount), reason: 'Months');
  expect(_incomeInActivity(money), taka(amount), reason: 'Activity');
}

final _cardInterest = Entry(
  id: 'late',
  kind: EntryKind.spent,
  day: december.today,
  name: 'Card interest',
  category: 'Bills',
  amount: taka(380),
  account: 'EBL card',
  source: EntrySource.email,
  interest: Interest.charged,
);

void main() {
  setUpAll(loadFonts);
  WidgetController.hitTestWarningShouldBeFatal = true;

  group('where interest counts', () {
    test('Regular, or nothing chosen yet: income like any other', () {
      for (final choice in [null, InterestIs.income]) {
        _expectIncome(_with(choice), 95210);
        expect(_with(choice).leftToGive, 0);
      }
    });

    test('Halal: in no income anywhere, but still in the account', () {
      _expectIncome(_halal, 95000);
      expect(_halal.leftToGive, taka(210));
      expect(_halal.have, december.have);
      expect(_halal.includesInterest('Trust Bank'), isTrue);
      expect(_halal.includesInterest('BRAC Bank'), isFalse);
      expect(entriesFile(_halal), contains('Interest to give away,"Bank interest"'));
    });

    test('Islamic account: halal profit, so income', () {
      final islamic = _halal.withIslamic('Trust Bank', true);
      _expectIncome(islamic, 95210);
      expect(islamic.leftToGive, 0);
      expect(islamic.entries.map((e) => e.name), contains('Halal profit'));
      final back = islamic.withIslamic('Trust Bank', false);
      _expectIncome(back, 95000);
      expect(back.entries.map((e) => e.name), contains('Bank interest'));
    });

    test('giving it away takes it from the account and is not spending', () {
      final given = _halal.withInterestGiven(from: 'BRAC Bank');
      expect(given.leftToGive, 0);
      expect(given.have, _halal.have - taka(210));
      expect(MonthNumbers(given).total.spent, MonthNumbers(_halal).total.spent);
      _expectIncome(given, 95000);
    });

    test('a payment already there can be the one that gave it away', () {
      final payment = december.entries.firstWhere((e) => e.kind == EntryKind.spent && e.day.month == 12);
      final marked = _halal.withChanged(payment, payment.asGivenAway());
      expect(marked.leftToGive, taka(210) - payment.amount < 0 ? 0 : taka(210) - payment.amount);
      expect(MonthNumbers(marked).total.spent, MonthNumbers(_halal).total.spent - payment.amount);
      final unmarked = marked.entries.firstWhere((e) => e.id == payment.id).asSpending(category: 'Other');
      expect(unmarked.interest, isNull);
    });

    test('interest a card charges stays spending', () {
      final charged = _halal.withEntryOnly(_cardInterest);
      expect(MonthNumbers(charged).total.spent, MonthNumbers(_halal).total.spent + taka(380));
      expect(charged.interestPaidOn('EBL card'), hasLength(1));
      expect(charged.withIslamic('EBL card', true).interestPaidOn('EBL card'), isEmpty);
      expect(charged.leftToGive, taka(210));
    });

    test('monthly interest is never taken for a salary', () {
      final november = december.entries
          .firstWhere((e) => e.interest != null)
          .copyWith(id: 'nov', day: DateTime.utc(2026, 11));
      final only = december.copyWith(
        entries: [november, ...december.entries.where((e) => e.interest == Interest.added)],
      );
      expect(only.foundSalary, isNull);
    });
  });

  group('interest or halal profit', () {
    test('is only asked with Halal', () {
      bool asks(MyMoney money) => money.openQuestions.any((q) => q.id == 'credited');
      expect(asks(december), isFalse);
      expect(asks(_with(InterestIs.income)), isFalse);
      expect(asks(_halal), isTrue);
    });

    test('halal profit marks the account, and taking the answer back unmarks it', () {
      final question = _halal.openQuestions.firstWhere((q) => q.id == 'credited');
      final profit = _halal.withAnswer(question.id, question.answers.last);
      expect(profit.isIslamic('BRAC Bank'), isTrue);
      _expectIncome(profit, 95140);
      final back = profit.withoutAnswer(question.id);
      expect(back.isIslamic('BRAC Bank'), isFalse);
      _expectIncome(back, 95000);

      final interest = _halal.withAnswer(question.id, question.answers.first);
      _expectIncome(interest, 95000);
      expect(interest.leftToGive, taka(350));
    });
  });

  testWidgets('Halal is chosen in Settings', (tester) async {
    await openApp(tester);
    await tap(tester, RegExp('^Settings'));
    await scrollTo(tester, button(RegExp('^Halal or Regular')));
    expect(find.text('Not chosen yet. Interest counts as income for now'), findsOneWidget);
    await tap(tester, RegExp('^Halal or Regular'));
    await tap(tester, RegExp('^Halal\\. '));
    expect(find.text('Halal is on'), findsOneWidget);
    await tester.tap(button('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Halal, interest is kept apart'), findsOneWidget);
  });

  testWidgets('giving interest away from Accounts', (tester) async {
    await openApp(tester, data: _halal);
    expect(words('Interest to give away'), findsOneWidget);
    await tap(tester, 'Accounts');
    expect(find.text('Includes interest'), findsOneWidget);
    await tap(tester, 'See where from');
    expect(words('Where it came from'), findsOneWidget);
    await tap(tester, 'I gave it away');
    expect(button(RegExp('^BRAC card')), findsNothing);
    await tester.tap(button(RegExp('^Trust Bank')).last);
    await tester.pumpAndSettle();
    expect(find.text('৳210 marked as given'), findsOneWidget);
    expect(words('Given away'), findsOneWidget);
    await tester.tap(button('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Includes interest'), findsNothing);
    expect(find.text('All given away'), findsOneWidget);
  });

  testWidgets('an Islamic account is marked on the entry', (tester) async {
    await openApp(tester, data: _halal);
    await tap(tester, RegExp('^Interest to give away'));
    await tap(tester, RegExp('^Trust Bank'));
    expect(words('Not in your income'), findsOneWidget);
    await tap(tester, RegExp('^Trust Bank is an Islamic account'));
    expect(words('Counted as income'), findsOneWidget);
    expect(words('Halal profit'), findsOneWidget);
  });

  testWidgets('a card says what it charged', (tester) async {
    await openApp(tester, data: _halal.withEntryOnly(_cardInterest));
    await tap(tester, 'Accounts');
    await tap(tester, RegExp('^EBL card,'));
    await scrollTo(tester, find.text('৳380 interest this month'));
    await tap(tester, RegExp('^৳380 interest this month'));
    expect(words('Interest you paid'), findsOneWidget);
  });

  testWidgets('an investment keeps the person’s own answer', (tester) async {
    await openApp(tester, data: _halal);
    await tap(tester, 'Accounts');
    await scrollTo(tester, button(RegExp('^IDLC mutual fund,')));
    await tap(tester, RegExp('^IDLC mutual fund,'));
    await scrollTo(tester, words('Is it halal?'));
    await tap(tester, 'Not halal');
    await tester.tap(button('Back'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Not halal. '), findsOneWidget);
  });

  testWidgets('with Regular, none of it shows', (tester) async {
    await openApp(tester, data: _with(InterestIs.income));
    await tap(tester, 'Accounts');
    expect(words('Interest to give away'), findsNothing);
    await tap(tester, RegExp('^Trust Bank,'));
    expect(find.textContaining('Islamic'), findsNothing);
  });

  for (final (size, scale) in [(const Size(320, 700), 1.0), (const Size(390, 844), 2.0)]) {
    testWidgets('fits ${size.width.round()} wide with text $scale times as large', (tester) async {
      await openApp(tester, data: _halal, look: LookName.bold, size: size, textScale: scale);
      await tap(tester, 'Accounts');
      await scrollTo(tester, button('See where from'));
      await tap(tester, 'See where from');
      await tap(tester, RegExp('^Trust Bank'));
      await scrollTo(tester, button(RegExp('is an Islamic account')));
    });
  }
}
