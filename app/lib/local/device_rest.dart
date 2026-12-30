import '../loading/rows.dart';
import 'device_tables.dart';
import 'views.dart';

/// Answers a request for rows, such as `accounts?select=*&order=created_at,id`, the way our server's database would.
/// It knows only what the app asks: `select`, with one table inside it such as `messages(channel,received_at)`,
/// `is.null`, `eq.` and `neq.` filters, `order` with `.desc` and `.nullslast`, `limit` and `offset`.
List<Row> answerRows(DeviceTables tables, String table, Map<String, String> query) {
  var rows = switch (table) {
    'shown_entries' => shownEntries(tables),
    'account_amounts' => accountAmounts(tables),
    _ => tables[table],
  };
  for (final MapEntry(key: column, value: test) in query.entries) {
    if (const {'select', 'order', 'limit', 'offset'}.contains(column)) continue;
    if (test == 'is.null') {
      rows = rows.where((r) => r[column] == null).toList();
    } else if (test.startsWith('eq.')) {
      rows = rows.where((r) => '${r[column]}' == test.substring(3)).toList();
    } else if (test.startsWith('neq.')) {
      rows = rows.where((r) => '${r[column]}' != test.substring(4)).toList();
    } else {
      throw UnsupportedError('The device can’t filter by $column=$test');
    }
  }
  if (query['order'] case final order?) rows = [...rows]..sort(_orderBy(order));
  final offset = int.tryParse(query['offset'] ?? '') ?? 0;
  final limit = int.tryParse(query['limit'] ?? '');
  rows = rows.skip(offset).take(limit ?? rows.length).toList();
  return [for (final row in rows) _select(tables, row, query['select'] ?? '*')];
}

Row _select(DeviceTables tables, Row row, String select) {
  if (select == '*') return Map.of(row);
  final picked = <String, Object?>{};
  for (final part in RegExp(r'(\w+)(?:\(([^)]*)\))?').allMatches(select)) {
    final name = part[1]!;
    if (part[2] == null) {
      picked[name] = row[name];
      continue;
    }
    // A table inside, found by its id: messages(channel,received_at) is the row of `messages` that `message_id` names.
    final other = tables.find(name, {'id': row['${name.substring(0, name.length - 1)}_id']});
    picked[name] = other == null ? null : {for (final column in part[2]!.split(',')) column: other[column]};
  }
  return picked;
}

int Function(Row, Row) _orderBy(String order) {
  final parts = [
    for (final part in order.split(','))
      (column: part.split('.').first, isDown: part.contains('.desc'), emptyLast: part.contains('.nullslast')),
  ];
  return (a, b) {
    for (final (:column, :isDown, :emptyLast) in parts) {
      final x = a[column], y = b[column];
      if (x == y) continue;
      // As in the database: empty comes last going up and first going down, unless told otherwise.
      if (x == null || y == null) return (x == null) == (emptyLast || !isDown) ? 1 : -1;
      final compared = _compare(x, y);
      if (compared != 0) return isDown ? -compared : compared;
    }
    return 0;
  };
}

int _compare(Object x, Object y) {
  if (x is num && y is num) return x.compareTo(y);
  if (x is bool && y is bool) return x == y ? 0 : (x ? 1 : -1);
  final (first, second) = ('$x', '$y');
  // Times may be written in more than one way, so they are compared as times.
  final (a, b) = (DateTime.tryParse(first), DateTime.tryParse(second));
  if (a != null && b != null && first.length > 10 && second.length > 10) return a.compareTo(b);
  return first.compareTo(second);
}
