import 'days.dart';

/// Things that come every month, such as rent on the 1st.
///
/// The 31st is the last day in a shorter month.
DateTime dayInMonth(DateTime month, int date) =>
    date > month.lastOfMonth.day ? month.lastOfMonth : DateTime.utc(month.year, month.month, date);

/// The first time it comes after a day.
DateTime nextMonthly(int date, {required DateTime after}) {
  final sameMonth = dayInMonth(after, date);
  return sameMonth.isAfter(after) ? sameMonth : dayInMonth(DateTime.utc(after.year, after.month + 1), date);
}

/// "1st", "2nd", "5th"
String ordinal(int date) {
  final ending = switch (date) {
    1 || 21 || 31 => 'st',
    2 || 22 => 'nd',
    3 || 23 => 'rd',
    _ => 'th',
  };
  return '$date$ending';
}
