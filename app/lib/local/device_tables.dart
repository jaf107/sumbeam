import 'dart:convert';

import '../loading/rows.dart';
import '../money/make_id.dart';
import 'columns.dart';

/// Everything one person keeps on this device, table by table, in the same shape as our database. It fills in what
/// the database fills in, keeps a value that may appear only once from appearing twice, and removes what belongs to a
/// row that goes, as `columns.dart` says.
class DeviceTables {
  DeviceTables({required this.person, Map<String, List<Row>>? rows, DateTime Function()? clock})
    : _rows = rows ?? {},
      _clock = clock ?? DateTime.now;

  /// Reads what [toJson] wrote.
  factory DeviceTables.fromJson(Map<String, Object?> json, {DateTime Function()? clock}) => DeviceTables(
    person: json['person']! as String,
    rows: {
      for (final MapEntry(:key, :value) in (json['rows']! as Map<String, Object?>).entries)
        key: [for (final row in value! as List) Map<String, Object?>.of(row as Row)],
    },
    clock: clock,
  );

  Map<String, Object?> toJson() => {'person': person, 'rows': _rows};

  /// The id of the person, as in `user_id`.
  final String person;
  final Map<String, List<Row>> _rows;
  final DateTime Function() _clock;

  DateTime now() => _clock().toUtc();

  /// The time as the database writes it.
  String nowText() => now().toIso8601String();

  /// The rows of a table. Change them only through this class.
  List<Row> operator [](String table) => _rows.putIfAbsent(table, () => []);

  /// The first row that has all these values, or null.
  Row? find(String table, Row same) =>
      this[table].where((row) => same.entries.every((e) => _same(row[e.key], e.value))).firstOrNull;

  /// A row with all of the table's columns. What [given] leaves out is filled in as the database does.
  Row filled(String table, Row given) {
    final known = columns[table];
    if (known == null) throw ArgumentError('No table $table');
    return {
      for (final MapEntry(key: column, value: fill) in known.entries)
        column: given.containsKey(column) ? given[column] : _fill(fill),
    };
  }

  /// Adds a row, with what the database fills in by itself. Like "on conflict do nothing", it gives null and adds
  /// nothing when a value that may appear only once is there already.
  Row? add(String table, Row given) {
    final row = filled(table, given);
    if (!given.containsKey('id') && row.containsKey('id')) row['id'] = idFromKey(table, row) ?? row['id'];
    if (clash(table, row) != null) return null;
    this[table].add(row);
    return row;
  }

  /// The row that already has a value [row] would repeat, where that may appear only once.
  Row? clash(String table, Row row) {
    for (final key in onlyOnce[table] ?? const <List<String>>[]) {
      // Two empty values never clash, as in the database, except where a table says otherwise.
      if (key.any((column) => row[column] == null) && table != 'card_fee_years') continue;
      final found = this[table].where((other) => other != row && key.every((c) => _same(other[c], row[c])));
      if (found.isNotEmpty) return found.first;
    }
    return null;
  }

  /// Removes the rows, and what belongs to them in other tables.
  void delete(String table, bool Function(Row row) test) {
    final gone = this[table].where(test).toList();
    if (gone.isEmpty) return;
    this[table].removeWhere(gone.contains);
    final ids = {for (final row in gone) row['id']};
    for (final link in links.where((l) => l.target == table)) {
      if (link.whenGone == 'delete') {
        delete(link.table, (row) => ids.contains(row[link.column]));
      } else {
        for (final row in this[link.table].where((row) => ids.contains(row[link.column]))) {
          row[link.column] = null;
        }
      }
    }
  }

  /// A row that is known by more than its id, such as a message by its Gmail id or an entry by its key, gets an id made
  /// from that. Then every device makes the same id for it, and sync finds one row instead of two.
  String? idFromKey(String table, Row row) {
    for (final key in onlyOnce[table] ?? const <List<String>>[]) {
      // The server fills in the owner of a message itself, so here it may still be empty.
      final values = [for (final column in key) column == 'user_id' ? row[column] ?? person : row[column]];
      if (key.contains('id') || values.contains(null)) continue;
      return idFrom([table, ...values]);
    }
    return null;
  }

  Object? _fill(String? fill) => switch (fill) {
    null || 'unknown' => null,
    'id' => makeId(),
    'person' => person,
    'now' => nowText(),
    'today' => nowText().substring(0, 10),
    _ => jsonDecode(fill),
  };
}

/// Whether two values from a row are the same, also for lists.
bool _same(Object? a, Object? b) => a is List && b is List ? jsonEncode(a) == jsonEncode(b) : a == b;
