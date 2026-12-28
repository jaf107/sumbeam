import '../money/days.dart';

/// How far back Sumbeam reads emails.
enum StartChoice {
  month,
  quarter,
  year,

  /// A day the person picked.
  day;

  /// The first day it reads. Null for a day the person still has to pick.
  DateTime? from(DateTime today) => switch (this) {
    month => today.firstOfMonth,
    quarter => today.plusDays(-90),
    year => DateTime.utc(today.year - 1, today.month, today.day),
    day => null,
  };
}

/// Where reading starts, and how far it got if the person went further back.
class EmailStart {
  const EmailStart(
    this.choice,
    this.day, {
    this.checkedAt,
    this.isUnfinished = false,
    this.total = 0,
    this.left = 0,
    this.added = 0,
    this.waiting = 0,
  });

  final StartChoice choice;
  final DateTime day;

  /// When the server last looked for new emails. Null before the first time.
  final DateTime? checkedAt;

  /// Whether emails still wait to be read, such as after "Read a period again".
  final bool isUnfinished;

  /// How many older emails there were to read. Zero if the person never went further back.
  final int total;
  final int left;

  /// How many entries came out of them, and how many of those wait in the Inbox.
  final int added;
  final int waiting;

  bool get isReading => left > 0;

  /// "26 September, the last 90 days"
  String words(DateTime today) => switch (choice) {
    StartChoice.month => '${startDay(day, today)}, this month',
    StartChoice.quarter => '${startDay(day, today)}, the last 90 days',
    StartChoice.year => '${startDay(day, today)}, the last year',
    StartChoice.day => startDay(day, today),
  };
}

/// "26 September", with the year if it isn't this one.
String startDay(DateTime day, DateTime today) => day.year == today.year ? day.longName : '${day.longName} ${day.year}';

/// How long Gmail takes for this many emails. It allows about 100 a minute.
String readingTime(int emails) {
  final minutes = (emails / 100).ceil();
  return minutes == 1 ? '1 minute' : '$minutes minutes';
}
