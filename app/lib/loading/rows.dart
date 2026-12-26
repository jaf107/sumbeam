import '../money/days.dart';

/// One row of a table, as the server sends it.
typedef Row = Map<String, Object?>;

/// Everything the server keeps for one person, table by table.
class Tables {
  const Tables(this._rows, {this.gmail, this.signIns = const []});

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

/// Bangladesh is always 6 hours ahead, with no summer time.
DateTime dhakaDay(DateTime moment) {
  final there = moment.toUtc().add(const Duration(hours: 6));
  return day(there.year, there.month, there.day);
}
