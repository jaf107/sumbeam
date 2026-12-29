import '../loading/rows.dart';
import '../sync/merge.dart';
import 'columns.dart';
import 'device_tables.dart';
import 'rebuild_on_device.dart';

/// Fills a new device with what our server keeps for the person, for the one-time move (docs/live-system.md, step 4).
/// [download] is the server's answer to `GET /gmail/download`.
///
/// The server gave entries and questions random ids, but each device makes them again from the messages, with ids made
/// from their keys, and sync never sends them. So they get those ids here, and what points at an entry follows it. Then
/// the entries are rebuilt. If that would lose anything the person made or changed, nothing is kept.
DeviceTables fromServer(String person, Row download, {DateTime Function()? clock}) {
  if ((download['unreadable'] as num? ?? 0) > 0) throw StateError('Some message text could not be opened.');
  final given = download['tables']! as Row;
  final tables = DeviceTables(person: person, clock: clock);
  for (final MapEntry(key: table, value: rows) in given.entries) {
    final known = columns[table] ?? (throw StateError('No table $table'));
    for (final row in (rows! as List).cast<Row>()) {
      if (row['user_id'] != person) throw StateError('A row in $table belongs to someone else.');
      tables[table].add({for (final column in known.keys) column: row[column]});
    }
  }

  for (final entry in [...tables['entries']]) {
    if (entry['source'] == 'message') giveKey(tables, entry, entry['key']! as String);
  }
  for (final question in tables['questions']) {
    question['id'] = tables.idFromKey('questions', question) ?? question['id'];
  }

  Map<String, int> count() => {
    for (final table in columns.keys) table: tables[table].where((r) => travels(table, r)).length,
  };
  final before = count();
  rebuildOnDevice(tables);
  final after = count();
  final lost = [
    for (final table in before.keys)
      if (after[table]! < before[table]!) table,
  ];
  if (lost.isNotEmpty) throw StateError('The rebuild would lose rows in ${lost.join(', ')}.');
  return tables;
}
