import '../look/icons.dart';
import 'days.dart';
import 'expected.dart';
import 'investment.dart';
import 'monthly.dart';
import 'my_money.dart';

enum ComingKind { bill, cardBill, investing, income }

/// Money expected to go out or come in, as one line of a list.
class ComingUp {
  const ComingUp({
    required this.name,
    required this.kind,
    required this.day,
    required this.amount,
    required this.icon,
    this.daysLate = 0,
    String? of,
  }) : of = of ?? name;

  final String name;
  final ComingKind kind;
  final DateTime day;
  final int amount;
  final AppIcon icon;
  final int daysLate;

  /// The bill, card, investment or expected money behind it. For a card's bill that is the card's name.
  final String of;

  /// "3 days late", or null when it isn't.
  String? get late => daysLate == 0 ? null : lateWords(daysLate);
}

String lateWords(int days) => days == 1 ? '1 day late' : '$days days late';

/// Everything still to come, worked out from bills, cards, investments and expected money.
extension Coming on MyMoney {
  List<ComingUp> get goingOut => _soonestFirst([
    for (final bill in bills)
      if (!bill.isDone(today))
        ComingUp(
          name: bill.name,
          kind: ComingKind.bill,
          day: bill.nextOn,
          amount: bill.amount,
          icon: bill.icon,
          daysLate: isAskedAbout(bill.name) ? 0 : bill.daysLate(today),
        ),
    for (final card in accounts)
      if (card.bill case final bill? when card.toPay > 0)
        ComingUp(
          name: '${card.name} bill',
          of: card.name,
          kind: ComingKind.cardBill,
          day: bill.dueOn,
          amount: card.toPay,
          icon: AppIcon.card,
          daysLate: today.difference(bill.dueOn).inDays.clamp(0, 9999),
        ),
    for (final one in investments)
      if ((one.monthly, one.monthlyDay) case (final amount?, final date?) when !one.isFinished && !one.isProvidentFund)
        ComingUp(
          name: one.name,
          kind: ComingKind.investing,
          day: nextMonthly(date, after: _lastPaid(one)),
          amount: amount,
          icon: AppIcon.chart,
        ),
  ]);

  /// An instalment isn't called late. The bank takes it, so it shows up by itself.
  DateTime _lastPaid(Investment one) {
    final paidToday = one.payments.any((payment) => payment.$1 == today);
    return paidToday ? today : today.plusDays(-1);
  }

  /// What the person expects, and the payout of each investment that has an end.
  List<Expected> get comingIn {
    final all = [
      ...expected,
      for (final one in investments)
        if (one.endsOn != null && !one.isFinished)
          Expected(
            name: one.name,
            amount: one.expected,
            when: When(one.endsOn!, isRough: one.endIsRough),
            into: one.fromAccount ?? mainAccount,
            investment: one,
          ),
    ];
    final never = DateTime.utc(9999);
    return all..sort((a, b) => (a.when?.day ?? never).compareTo(b.when?.day ?? never));
  }

  Expected? expectedCalled(String name) => comingIn.where((e) => e.name == name).firstOrNull;

  Expected? get salary => expectedCalled(Expected.salary);

  /// Not while the Inbox asks whether it is here already.
  int daysLate(Expected one) =>
      one.when == null || isAskedAbout(one.name) ? 0 : today.difference(one.when!.day).inDays.clamp(0, 9999);

  /// Late, and the person hasn't said "not yet" this week.
  List<Expected> get lateToAsk => [
    for (final one in comingIn)
      if (daysLate(one) > 0 && !(asksAgainOn[one.name]?.isAfter(today) ?? false)) one,
  ];

  bool isAskedAbout(String name) => openQuestions.any((q) => q.answers.any((a) => a.settles == name));

  /// Both directions, soonest first. Without a day or an amount there is no line to draw on Home.
  List<ComingUp> get comingUp => _soonestFirst([
    ...goingOut,
    for (final one in comingIn)
      if ((one.when, one.amount) case (final expectedOn?, final amount?))
        ComingUp(
          name: one.name,
          kind: ComingKind.income,
          day: expectedOn.day,
          amount: amount,
          icon: one.investment == null ? AppIcon.plus : AppIcon.calendar,
          daysLate: daysLate(one),
        ),
  ]);
}

/// On the same day, money going out comes before money coming in.
List<ComingUp> _soonestFirst(List<ComingUp> all) => all
  ..sort((a, b) {
    final byDay = a.day.compareTo(b.day);
    return byDay != 0 ? byDay : a.kind.index.compareTo(b.kind.index);
  });

/// The three that Home has room for: the next ones, and always the next income if there is any.
List<ComingUp> nextThree(List<ComingUp> all) => nextFew(all, 3);

/// The same for a screen with room for more of them.
List<ComingUp> nextFew(List<ComingUp> all, int count) {
  final sorted = _soonestFirst([...all]);
  if (sorted.length <= count) return sorted;
  final next = sorted.take(count).toList();
  final income = sorted.where((c) => c.kind == ComingKind.income).firstOrNull;
  if (income != null && !next.contains(income)) next.last = income;
  return next;
}

/// How much the bills before the next income come to above what the person has. Zero when there is enough.
int shortBeforeIncome(List<ComingUp> all, int have) {
  final income = all.where((c) => c.kind == ComingKind.income).map((c) => c.day).toList()..sort();
  if (income.isEmpty) return 0;
  final due = all
      .where((c) => c.kind != ComingKind.income && !c.day.isAfter(income.first))
      .fold(0, (sum, c) => sum + c.amount);
  return due > have ? due - have : 0;
}
