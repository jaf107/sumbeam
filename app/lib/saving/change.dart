/// One change to one row. The server saves a whole list of them, or none.
class Change {
  /// Leaves a row that is there already as it is.
  const Change.add(this.table, this.row) : what = 'add';

  /// Changes the row, or adds it.
  const Change.put(this.table, this.row) : what = 'put';

  /// Removes every row that has all these values.
  const Change.delete(this.table, this.row) : what = 'delete';

  final String what;
  final String table;
  final Map<String, Object?> row;

  Map<String, Object?> toJson() => {'do': what, 'table': table, 'row': row};

  @override
  String toString() => '$what $table $row';
}

/// "2026-12-05", the way the database writes a day.
String? dateText(DateTime? day) => day?.toIso8601String().substring(0, 10);
