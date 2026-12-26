/// Dates in the app are days without a time. UTC keeps every day exactly 24 hours long.
DateTime day(int year, int month, int date) => DateTime.utc(year, month, date);

const _months = [
  'January', 'February', 'March', 'April', 'May', 'June', //
  'July', 'August', 'September', 'October', 'November', 'December',
];
const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

extension DayNames on DateTime {
  String get monthName => _months[month - 1];
  String get shortMonth => monthName.substring(0, 3);
  String get weekdayName => _weekdays[weekday - 1];

  /// "5 December"
  String get longName => '${this.day} $monthName';

  /// "5 Dec"
  String get shortName => '${this.day} $shortMonth';

  DateTime plusDays(int days) => add(Duration(days: days));
  DateTime get firstOfMonth => DateTime.utc(year, month);
  DateTime get lastOfMonth => DateTime.utc(year, month + 1, 0);
}
