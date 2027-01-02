import '../loading/rows.dart';
import '../sync/merge.dart';
import 'columns.dart';
import 'device_tables.dart';
import 'relabel.dart';

/// What a backup file holds of this device: every table but the ones that belong to one device, such as its Gmail key,
/// and the time of each edit that sync knows.
Row backupOf(DeviceTables tables, SyncState sync) => {
  'made': tables.nowText(),
  'person': tables.person,
  'rows': {
    for (final table in columns.keys)
      if (!staysHere.contains(table)) table: tables[table],
  },
  'sync': sync.forBackup,
};

/// Whether there is nothing here but what Sumbeam made by itself: the settings and the first Cash.
bool isUntouched(DeviceTables tables) => columns.keys
    .where((table) => !staysHere.contains(table) && table != 'settings')
    .every(
      (table) => table == 'accounts'
          ? tables[table].length < 2 && tables[table].every((account) => account['type'] == 'cash')
          : tables[table].isEmpty,
    );

/// The rows of what [backupOf] gave, for [person], and what sync knows of them. An older Sumbeam may have made the
/// file, so each row is given the columns it lacks.
///
/// What sync didn't know yet counts as set when the backup was made. Then an edit made on another device after that
/// day wins over it.
({Map<String, List<Row>> rows, Row sync}) fromBackup(Row backup, String person, String device) {
  final given = backup['sync']! as Row;
  final from = backup['person']! as String;
  final named = from == person
      ? {...backup, 'known': given['known']}
      : relabel({...backup, 'known': given['known']}, from: from, to: person);
  final made = DateTime.parse(backup['made']! as String);
  final tables = DeviceTables(person: person, clock: () => made);
  final rows = named['rows']! as Row;
  for (final table in columns.keys.where((table) => !staysHere.contains(table))) {
    tables[table].addAll([for (final row in (rows[table] as List?) ?? const []) tables.filled(table, row as Row)]);
  }
  final sync = SyncState({...given, 'known': named['known']});
  findChanges(tables, sync, device);
  return (
    rows: {
      for (final table in columns.keys)
        if (!staysHere.contains(table)) table: tables[table],
    },
    sync: sync.forBackup,
  );
}
