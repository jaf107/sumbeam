import 'changes.dart';
import 'coming_up.dart';
import 'entry.dart';
import 'expected.dart';
import 'investment.dart';
import 'monthly_bill.dart';
import 'my_money.dart';

/// Changes to what is still to come: bills, expected money and payouts.
extension PlanChanges on MyMoney {
  /// Adds a bill, or swaps the one with the same name.
  MyMoney withBill(MonthlyBill bill) => copyWith(
    bills: [
      for (final old in bills) old.name == bill.name ? bill : old,
      if (!bills.any((b) => b.name == bill.name)) bill,
    ],
  );

  MyMoney withoutBill(String name) => copyWith(bills: [...bills.where((b) => b.name != name)]);

  /// Adds expected money, or swaps the one with the same name. A payout is kept with its investment.
  MyMoney withExpected(Expected one) {
    if (one.investment case final investment?) {
      return withInvestment(
        investment
            .withEnd(endsOn: one.when?.day, isRough: one.when?.isRough ?? false, expected: one.amount)
            .payingInto(one.into),
      );
    }
    return copyWith(
      expected: [
        for (final old in expected) old.name == one.name ? one : old,
        if (!expected.any((e) => e.name == one.name)) one,
      ],
    );
  }

  /// Stops waiting for it. An investment stays, without its end.
  MyMoney withoutExpected(Expected one) => one.investment == null
      ? copyWith(expected: [...expected.where((e) => e.name != one.name)])
      : withInvestment(one.investment!.withEnd(endsOn: null, expected: null));

  /// The day it comes, or null when it isn't fixed.
  MyMoney withSalary(Expected? salary) {
    final next = copyWith(settings: settings.copyWith(hasSaidSalary: true));
    if (salary != null) return next.withExpected(salary);
    return next.copyWith(expected: [...expected.where((e) => !e.isSalary)]);
  }

  /// Sumbeam doesn't ask about this shop again.
  MyMoney notMonthly(String name) => copyWith(settings: settings.copyWith(notMonthly: {...settings.notMonthly, name}));

  /// Whether a name is taken. Bills, expected money and investments are told apart by it.
  bool isPlanned(String name) {
    final names = [...bills.map((b) => b.name), ...expected.map((e) => e.name), ...investments.map((i) => i.name)];
    return names.any((taken) => taken.toLowerCase() == name.toLowerCase());
  }

  /// "Not yet." Asks again in a week.
  MyMoney notYet(Expected one) => copyWith(asksAgainOn: {...asksAgainOn, one.name: today.add(const Duration(days: 7))});

  /// It arrived, and the person typed how much.
  MyMoney withArrived(Expected one, int amount) => withEntry(
    Entry(
      id: newId,
      kind: EntryKind.income,
      day: today,
      name: one.name,
      category: 'Income',
      amount: amount,
      account: one.into,
      wasExpected: true,
    ),
  )._moveOn(one);

  /// An investment paid. What was put in comes back as a move, and only the rest is income.
  ///
  /// With [isAll] false it was a part, and the rest is still in.
  MyMoney withPayout(Investment investment, int amount, {required String into, bool isAll = true}) {
    final back = amount < investment.putIn ? amount : investment.putIn;
    var next = this;
    if (back > 0) {
      next = next.withEntry(
        Entry(
          id: next.newId,
          kind: EntryKind.moved,
          day: today,
          name: '${investment.name} ${isAll ? 'paid out' : 'paid a part'}',
          category: 'Transfer',
          amount: back,
          account: investment.name,
          toAccount: into,
          wasExpected: true,
        ),
      );
    }
    if (amount > back) {
      next = next.withEntry(
        Entry(
          id: next.newId,
          kind: EntryKind.income,
          day: today,
          name: '${investment.name} profit',
          category: 'Income',
          amount: amount - back,
          account: into,
          wasExpected: true,
        ),
      );
    }
    return next.withInvestment(isAll ? investment.finishedWith(amount) : investment.withPartBack(amount));
  }

  /// An answer in the Inbox said that a bill was paid or that money is here. The entry exists already.
  MyMoney withSettled(String name, int amount) {
    if (bills.where((b) => b.name == name).firstOrNull case final bill?) return withBill(bill.done('Already paid'));
    final one = expectedCalled(name);
    if (one == null) return this;
    if (one.investment case final investment?) return withInvestment(investment.finishedWith(amount));
    return _moveOn(one);
  }

  /// To next month, or gone when it comes once.
  MyMoney _moveOn(Expected one) => one.everyMonth ? withExpected(one.nextMonth) : withoutExpected(one);
}
