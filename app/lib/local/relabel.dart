import 'dart:convert';

import '../loading/rows.dart';
import 'device_tables.dart';

final _id = RegExp('[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}');

/// Gives a guest's data the id of the account they just added (P3). Every device of one account must make the same id
/// for the same message or entry (`idFromKey`), or sync would show it twice. So each id made from the guest's label is
/// made again from the account's, and every place that names an old id names the new one.
///
/// Only before sync was ever on: a guest can't sync, so no other device knows the old ids.
Row relabel(Row tables, {required String from, required String to}) {
  final (before, after) = (DeviceTables(person: from), DeviceTables(person: to));
  final rows = (tables['rows']! as Row).map((table, list) => MapEntry(table, (list! as List).cast<Row>()));
  final renamed = <Object?, String>{from: to};
  Object? rename(Object? value) => switch (value) {
    final List<Object?> list => [for (final item in list) rename(item)],
    final Row row => {for (final MapEntry(:key, :value) in row.entries) key: rename(value)},
    // An id can be part of a longer text too, such as the message in an entry's key.
    final String text when !renamed.containsKey(text) => text.replaceAllMapped(_id, (id) => renamed[id[0]] ?? id[0]!),
    _ => renamed[value] ?? value,
  };
  // An entry's id is made from its key, which names a message, whose id changes too. So it goes round until no id
  // changes any more.
  final made = [
    for (final MapEntry(key: table, value: list) in rows.entries)
      for (final row in list)
        if (row['id'] != null && before.idFromKey(table, row) == row['id']) (table, row),
  ];
  for (var isChanging = true; isChanging;) {
    isChanging = false;
    for (final (table, row) in made) {
      final id = after.idFromKey(table, {...rename(row)! as Row, 'user_id': to});
      if (id == null || renamed[row['id']] == id) continue;
      renamed[row['id']] = id;
      isChanging = true;
    }
  }
  return {
    ...tables,
    // What sync knows, when it comes along (`backup_on_device.dart`). It names each row with a list of values as text.
    if (tables['known'] case final Row known)
      'known': {
        for (final MapEntry(key: table, value: rows) in known.entries)
          table: {
            for (final MapEntry(:key, :value) in (rows! as Row).entries)
              jsonEncode(rename(jsonDecode(key))): rename(value),
          },
      },
    'person': to,
    'rows': {for (final MapEntry(key: table, value: list) in rows.entries) table: rename(list)},
  };
}
