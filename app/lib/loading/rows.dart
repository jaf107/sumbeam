import '../money/days.dart';

/// One row of a table, as the server sends it.
typedef Row = Map<String, Object?>;

/// Everything the server keeps for one person, table by table.
class Tables {
  const Tables(this._rows, {this.gmail, this.signIns = const []});

  /// Reads what [toKept] wrote.
  factory Tables.fromKept(Row kept) => Tables(
    {for (final MapEntry(:key, :value) in (kept['rows']! as Row).entries) key: (value! as List).cast<Row>()},
    gmail: kept['gmail'] as Row?,
    signIns: (kept['signIns']! as List).cast<Row>(),
  );

  Row toKept() => {'rows': _rows, 'gmail': gmail, 'signIns': signIns};

  final Map<String, List<Row>> _rows;

  /// Null when Gmail was never connected.
  final Row? gmail;

  /// Apple, Google and email, as the server lists them.
  final List<Row> signIns;

  List<Row> operator [](String table) => _rows[table] ?? const [];
}

extension ReadRow on Row {
  String text(String column) => this[column] as String? ?? '';
  String? textOrNull(String column) => this[column] as String?;
  int? amount(String column) => (this[column] as num?)?.toInt();
  bool yes(String column) => this[column] == true;
  List<String> list(String column) => [...?(this[column] as List?)?.cast<String>()];

  /// A day without a time, such as when a bill is due.
  DateTime? date(String column) {
    final written = textOrNull(column);
    return written == null ? null : DateTime.parse('${written}T00:00:00Z');
  }

  /// The day in Dhaka on which something happened.
  DateTime? dayOf(String column) {
    final written = textOrNull(column);
    return written == null ? null : dhakaDay(DateTime.parse(written));
  }
}

/// Sorts rows of entry_messages by when the message came.
int latestMessageFirst(Row a, Row b) =>
    (b['messages']! as Row).text('received_at').compareTo((a['messages']! as Row).text('received_at'));

/// Bangladesh is always 6 hours ahead, with no summer time.
DateTime dhakaDay(DateTime moment) {
  final there = moment.toUtc().add(const Duration(hours: 6));
  return day(there.year, there.month, there.day);
}

/// "6:02 pm" in Dhaka. Null at midnight, which is how a message without a time is kept.
String? dhakaClock(DateTime moment) {
  final there = moment.toUtc().add(const Duration(hours: 6));
  if (there.hour == 0 && there.minute == 0 && there.second == 0) return null;
  final minute = '${there.minute}'.padLeft(2, '0');
  return '${(there.hour + 11) % 12 + 1}:$minute ${there.hour < 12 ? 'am' : 'pm'}';
}
