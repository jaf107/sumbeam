import 'days.dart';
import 'investment.dart';
import 'monthly.dart';

/// When money should come: a day, or "some time in" a month.
class When {
  const When(this.day, {this.isRough = false});

  /// For a rough month, its last day. Before that, nothing is late.
  final DateTime day;
  final bool isRough;

  /// "5 January", or "Some time in January". Next year's months would sound like this year's without the year.
  String name(DateTime today) {
    final year = day.difference(today).inDays > 330 ? ' ${day.year}' : '';
    return isRough ? 'Some time in ${day.monthName}$year' : '${day.longName}$year';
  }

  String inSentence(DateTime today) => isRough ? name(today).replaceFirst('Some', 'some') : 'on ${name(today)}';

  When nextMonth(int date) {
    final month = DateTime.utc(day.year, day.month + 1);
    return isRough ? When(month.lastOfMonth, isRough: true) : When(dayInMonth(month, date));
  }
}

/// Money that should arrive, such as a salary or a payout. It joins the total only when it does.
class Expected {
  const Expected({
    required this.name,
    this.amount,
    this.when,
    this.everyMonth = false,
    this.date,
    required this.into,
    this.investment,
  });

  /// What the salary is called everywhere. There is at most one.
  static const salary = 'Salary';

  final String name;

  /// Null when the person isn't sure.
  final int? amount;
  final When? when;
  final bool everyMonth;

  /// For every month: the day of the month, which a short month would otherwise forget.
  final int? date;

  /// The account it goes into.
  final String into;

  /// Set when it is the payout of an investment. Then only the profit is income.
  final Investment? investment;

  bool get isSalary => name == salary;

  /// A new [when] is for this time only. [withWhen] also moves the months after it.
  Expected copyWith({When? when, String? into}) =>
      _copy(amount: amount, when: when ?? this.when, into: into ?? this.into);

  /// Null means "not sure".
  Expected withAmount(int? amount) => _copy(amount: amount, when: when, into: into);
  Expected withWhen(When? when) => _copy(amount: amount, when: when, into: into, date: when?.day.day);

  Expected get nextMonth => copyWith(when: when?.nextMonth(date ?? when!.day.day));

  Expected _copy({required int? amount, required When? when, required String into, int? date}) => Expected(
    name: name,
    amount: amount,
    when: when,
    everyMonth: everyMonth,
    date: date ?? this.date,
    into: into,
    investment: investment,
  );
}
