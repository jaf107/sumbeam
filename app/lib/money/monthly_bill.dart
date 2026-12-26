import '../look/icons.dart';
import 'days.dart';
import 'monthly.dart';

/// A bill that comes every month, such as rent.
class MonthlyBill {
  const MonthlyBill({
    required this.name,
    required this.amount,
    required this.date,
    this.icon = AppIcon.bill,
    required this.doneUntil,
    this.doneBecause,
  });

  final String name;
  final int amount;

  /// The day of the month, from 1 to 31.
  final int date;
  final AppIcon icon;

  /// Nothing up to this day is still to pay. The next one is the first after it.
  final DateTime doneUntil;

  /// "Already paid" or "Skipped".
  final String? doneBecause;

  DateTime get nextOn => nextMonthly(date, after: doneUntil);

  /// Paid or skipped before its day came.
  bool isDone(DateTime today) => doneBecause != null && !doneUntil.isBefore(today);

  int daysLate(DateTime today) => today.difference(nextOn).inDays.clamp(0, 9999);

  MonthlyBill done(String because) => _copy(amount, nextOn, because);

  /// Takes "Already paid" or "Skipped" back.
  MonthlyBill notDone() => _copy(amount, doneUntil.plusDays(-1), null);

  MonthlyBill withAmount(int amount) => _copy(amount, doneUntil, doneBecause);

  MonthlyBill _copy(int amount, DateTime doneUntil, String? doneBecause) =>
      MonthlyBill(name: name, amount: amount, date: date, icon: icon, doneUntil: doneUntil, doneBecause: doneBecause);
}
