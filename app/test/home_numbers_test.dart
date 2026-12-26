import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/home/bar_heights.dart';
import 'package:sumbeam/home/home_choice.dart';
import 'package:sumbeam/money/my_money.dart';
import 'package:sumbeam/home/home_numbers.dart';
import 'package:sumbeam/home/places.dart';
import 'package:sumbeam/made_up/december.dart';
import 'package:sumbeam/money/account.dart';
import 'package:sumbeam/money/coming_up.dart';
import 'package:sumbeam/money/days.dart';
import 'package:sumbeam/money/entry.dart';
import 'package:sumbeam/money/taka.dart';
import 'package:sumbeam/look/icons.dart';

HomeNumbers _numbers([HomeChoice choice = const HomeChoice()]) => HomeNumbers(december, choice);

MyMoney _with(List<Entry> entries, {DateTime? today}) =>
    MyMoney(today: today ?? day(2026, 12, 25), accounts: const [], entries: entries, comingUp: const []);

Entry _spent(DateTime day, int amount, {String name = 'Shop', String category = 'Food'}) => Entry(
  id: '$day$name',
  kind: EntryKind.spent,
  day: day,
  name: name,
  category: category,
  amount: taka(amount),
  account: 'Cash',
);

void main() {
  test('amounts are shown in whole taka', () {
    expect(showTaka(12550000), '৳125,500');
    expect(showTaka(-99), '−৳1');
    expect(showChange(30000), '+৳300');
    expect(showTaka(0), '৳0');
  });

  test('the total leaves cards out and never hides a missing amount', () {
    expect(totalHave(december.accounts), taka(125500));
    final places = placesFor(const [
      Account(name: 'City Bank', kind: AccountKind.bank, amount: 1000),
      Account(name: 'Nagad', kind: AccountKind.mobileWallet, amount: null),
      Account(name: 'Card', kind: AccountKind.card, amount: 5000),
    ]);
    expect([for (final p in places) (p.name, p.amount)], [('City Bank', 1000), ('Nagad', null)]);
    expect(whereSentence(places), 'In City Bank');
    expect(whereSentence(placesFor(december.accounts)), 'In banks, MFS and cash');
  });

  group('December', () {
    test('spending', () {
      final numbers = _numbers();
      expect(numbers.title, 'Spent in December');
      expect(numbers.totalText, '৳43,550');
      expect(numbers.comparison, '৳1,850 less than Nov');
      expect(numbers.groups.first.name, 'Food');
    });

    test('moves between own accounts and card bills count nowhere', () {
      final names = {
        for (final view in MoneyView.values) ..._numbers(HomeChoice(view: view)).entries.map((e) => e.name),
      };
      expect(names, isNot(contains('BRAC card bill')));
      expect(names, isNot(contains('IDLC mutual fund')));
      expect(names, contains('Salary'));
    });

    test('both', () {
      final numbers = _numbers(const HomeChoice(view: MoneyView.both));
      expect((numbers.title, numbers.totalText), ('Kept in December', '+৳51,660'));
      expect(numbers.groups.first.name, Group.kept);
    });

    test('a category, then a shop, then a day, and back', () {
      var choice = const HomeChoice().withFilter(const InCategory('Food'));
      expect(_numbers(choice).title, 'Food in December');
      choice = choice.withFilter(const AtShop('Shwapno')).onDay(day(2026, 12, 25));
      expect((_numbers(choice).title, _numbers(choice).totalText), ('Shwapno today', '৳1,860'));
      choice = choice.onDay(day(2026, 12, 9));
      expect(_numbers(choice).title, 'Shwapno on 9 December');
      expect(_numbers(choice.oneStepBack().oneStepBack()).title, 'Food in December');
    });

    test('inside the smaller ones, one category can still be opened', () {
      const smaller = SmallerOnes(['Health', 'Bills'], areShops: false);
      final choice = const HomeChoice().withFilter(smaller).withFilter(const InCategory('Health'));
      expect(_numbers(choice).totalText, '৳1,420');
    });
  });

  test('every way of looking at it adds up', () {
    for (final view in MoneyView.values) {
      for (final period in Period.values) {
        final base = HomeChoice(view: view, period: period);
        final numbers = _numbers(base);
        final reason = '$view $period';
        expect(numbers.days.fold(0, (sum, d) => sum + d.spent), numbers.spent, reason: reason);
        expect(numbers.days.fold(0, (sum, d) => sum + d.income), numbers.income, reason: reason);
        final tiles = numbers.groups.fold(0, (sum, g) => sum + g.amount);
        final shouldBe = numbers.isBoth && numbers.total > 0
            ? numbers.income
            : numbers.spent + (numbers.isBoth ? 0 : numbers.income);
        expect(tiles, shouldBe, reason: reason);
      }
    }
  });

  test('periods start and end on the right days', () {
    expect([_numbers().days.length, _numbers().days.last.day], [31, day(2026, 12, 31)]);
    expect(_numbers(const HomeChoice(period: Period.sevenDays)).days.first.day, day(2026, 12, 19));
    expect(_numbers(const HomeChoice(period: Period.thirtyDays)).days.first.day, day(2026, 11, 26));
  });

  test('a longer month is compared with all of a shorter one', () {
    final data = _with([_spent(day(2027, 2, 28), 100), _spent(day(2027, 3, 31), 40)], today: day(2027, 3, 31));
    expect(HomeNumbers(data, const HomeChoice()).comparison, '৳60 less than Feb');
  });

  test('January is compared with December of the year before', () {
    final data = _with([_spent(day(2026, 12, 2), 100), _spent(day(2027, 1, 2), 140)], today: day(2027, 1, 5));
    expect(HomeNumbers(data, const HomeChoice()).comparison, '৳40 more than Dec');
  });

  test('empty states say what is missing', () {
    expect(HomeNumbers(_with([]), const HomeChoice()).emptyText, contains('after your first entry'));
    final yesterday = const HomeChoice().onDay(day(2026, 12, 24));
    final data = _with([_spent(day(2026, 12, 25), 10)]);
    expect(HomeNumbers(data, yesterday).emptyText, 'You spent nothing on this day.');
  });

  test('one huge day is cut so the others can still be seen', () {
    final data = _with([_spent(day(2026, 12, 3), 1000), _spent(day(2026, 12, 9), 85000)]);
    final heights = BarHeights(HomeNumbers(data, const HomeChoice()));
    expect(heights.isBarCut(taka(85000)), isTrue);
    expect(heights.heightOf(taka(85000)), BarHeights.single);
    expect(heights.heightOf(taka(1000)), greaterThan(40));
  });

  group('coming up', () {
    ComingUp coming(String name, ComingKind kind, int date, int amount) =>
        ComingUp(name: name, kind: kind, day: day(2027, 1, date), amount: taka(amount), icon: AppIcon.bill);
    final all = [
      coming('Rent', ComingKind.bill, 1, 18000),
      coming('Internet', ComingKind.bill, 3, 1500),
      coming('Phone', ComingKind.bill, 4, 500),
      coming('Salary', ComingKind.income, 5, 95000),
      coming('Card', ComingKind.bill, 12, 9000),
    ];

    test('always has room for the next income', () {
      expect([for (final c in nextThree(all)) c.name], ['Rent', 'Internet', 'Salary']);
    });

    test('warns only when the bills before it are more than there is', () {
      expect(shortBeforeIncome(all, taka(20000)), 0);
      expect(shortBeforeIncome(all, taka(15000)), taka(5000));
      expect(shortBeforeIncome([], 0), 0);
    });
  });
}
