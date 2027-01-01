import 'dart:convert';

import '../loading/rows.dart';
import '../local/columns.dart';
import '../local/device_tables.dart';

/// Sync across devices (G16). Each device finds what changed in its own tables, and merges what the others changed.
///
/// A change is about one row: `{t: table, k: which row, at: when and where, set: {column: value}}`, with `add: true`
/// when the row is new, or `gone: true` when it was removed. Each column keeps the latest value set on any device, so
/// two devices that edit different things of one entry both keep their edit, and the same thing edited twice keeps the
/// later edit. A row that was removed stays removed, unless it is added again later.
///
/// Merging gives the same tables on every device, whatever the order in which the changes arrive.

/// Tables that stay on each device: its sign-ins, the server's keys for Gmail and the Shortcut, the card statements'
/// PDFs, which each device fetches from Gmail itself (CC18), and the day's rates, which each device reads from our
/// server (C34).
const staysHere = {'devices', 'gmail_states', 'gmail_connections', 'sms_keys', 'card_statements', 'rates'};

/// Each device makes these again from the messages by itself, with the same ids, so they never travel. What the person
/// changed on them is in `corrections` and the other tables, which do.
bool travels(String table, Row row) => switch (table) {
  'entries' || 'balances' => row['source'] != 'message',
  'entry_messages' => false,
  'questions' => row['answer'] != null,
  _ => !staysHere.contains(table),
};

/// What this device remembers about sync, kept in its locked copy.
class SyncState {
  SyncState(this.json);

  /// Written as it changes, so it can be kept as it is.
  final Row json;

  bool get isOn => json['on'] == true;
  set isOn(bool on) => json['on'] = on;

  /// This device's id, made the first time.
  String device(String Function() makeId) => json['device'] as String? ?? (json['device'] = makeId());

  /// Every row that ever travelled, by table and row: `c` its columns, `s` when each was last set (`+` added,
  /// `-` removed). A removed row is remembered too, so a late edit can't bring it back.
  Row get _known => json['known'] = json['known'] as Row? ?? <String, Object?>{};

  Row _table(String table) => _known[table] = _known[table] as Row? ?? <String, Object?>{};

  /// Changes made here and not sent yet.
  List<Row> get waiting => json['waiting'] = [...?(json['waiting'] as List?)?.cast<Row>()];
  set waiting(List<Row> changes) => json['waiting'] = changes;

  /// From when the server's changes are read next.
  String? get readFrom => json['readFrom'] as String?;
  set readFrom(String? at) => json['readFrom'] = at;

  /// True once the person's locked key was seen on our server. When it is gone later, sync was turned off everywhere.
  bool get sawKey => json['sawKey'] == true;
  set sawKey(bool saw) => json['sawKey'] = saw;

  /// The time of the newest change of another device that is merged here, as our server wrote it.
  String? get newest => json['newest'] as String?;
  set newest(String? at) => json['newest'] = at;

  /// Our server's copy was deleted, so the next sync sends everything again.
  bool get sendsAll => json['sendsAll'] == true;
  set sendsAll(bool all) => json['sendsAll'] = all;

  /// What a backup file holds of this: each edit and its time, so an old file never wins over a newer edit.
  Row get forBackup => {'known': _known, 'clock': ?json['clock']};

  /// Takes in what [forBackup] gave, on a device that just opened the file. All of it goes out the next time it syncs.
  void startFromBackup(Row kept) {
    json.addAll(kept);
    this
      ..sendsAll = true
      ..readFrom = null
      ..newest = null;
  }

  /// Turns sync off after the locked copy was deleted. What is known stays, with the time of each edit, so that sync
  /// turned on again never puts an old value over a newer one.
  void stop() => this
    ..isOn = false
    ..sawKey = false
    ..sendsAll = true
    ..waiting = []
    ..readFrom = null
    ..newest = null;

  /// Everything known, as changes with their own times. Merging them on a device that has them changes nothing.
  List<Row> get everything => [
    for (final MapEntry(key: table, value: rows) in _known.entries)
      for (final MapEntry(:key, value: row) in (rows! as Row).entries) ..._changesOf(table, key, row! as Row),
  ];

  static Iterable<Row> _changesOf(String table, String key, Row row) {
    final (cells, stamps) = (row['c']! as Row, row['s']! as Row);
    return {...stamps.values}.map(
      (at) => {
        't': table,
        'k': key,
        'at': at,
        if (stamps['+'] == at) 'add': true,
        if (stamps['-'] == at) 'gone': true,
        'set': {
          for (final column in cells.keys)
            if (stamps[column] == at) column: cells[column],
        },
      },
    );
  }

  /// A new time for a change made here: later than any change seen so far, even when this device's clock is behind.
  String _tick(DateTime now, String device) {
    final last = json['clock'] as int? ?? 0;
    final next = now.millisecondsSinceEpoch > last ? now.millisecondsSinceEpoch : last + 1;
    json['clock'] = next;
    return '${'$next'.padLeft(15, '0')}.$device';
  }

  void _saw(String at) {
    final time = int.parse(at.substring(0, 15));
    if (time > (json['clock'] as int? ?? 0)) json['clock'] = time;
  }

  /// Takes in one change. True when any of it is newer than what is known.
  bool _take(Row change) {
    final table = _table(change['t']! as String);
    final row = table[change['k']! as String] = table[change['k']! as String] as Row? ?? <String, Object?>{};
    final cells = row['c'] = row['c'] as Row? ?? <String, Object?>{};
    final stamps = row['s'] = row['s'] as Row? ?? <String, Object?>{};
    final at = change['at']! as String;
    var isNewer = false;
    bool newer(String slot, [String? time]) {
      if ((stamps[slot] as String? ?? '').compareTo(time ?? at) >= 0) return false;
      stamps[slot] = time ?? at;
      return isNewer = true;
    }

    if (change['add'] == true) newer('+');
    if (change['gone'] == true) newer('-');
    for (final MapEntry(key: column, value: value) in ((change['set'] as Map?) ?? const {}).entries) {
      if (newer(column as String)) cells[column] = value;
    }
    // Columns a new row only has because nobody set them count as set at the start of time: any real edit wins.
    final start = '${'0' * 15}${at.substring(15)}';
    for (final MapEntry(key: column, value: value) in ((change['base'] as Map?) ?? const {}).entries) {
      if (newer(column as String, start)) cells[column] = value;
    }
    return isNewer;
  }
}

bool _isThere(Row known) {
  final stamps = known['s']! as Row;
  return (stamps['+'] as String? ?? '').compareTo(stamps['-'] as String? ?? '') > 0;
}

/// Finds what changed in [tables] since the last time, and remembers it as known. Rows the person never touched and
/// rows made from messages give nothing.
List<Row> findChanges(DeviceTables tables, SyncState state, String device) {
  final at = state._tick(tables.now(), device);
  final found = <Row>[];
  for (final table in columns.keys.where((t) => !staysHere.contains(t))) {
    final known = state._table(table);
    final here = {
      for (final row in tables[table])
        // A copy, so a list changed later in the row doesn't change what is known.
        if (travels(table, row)) _rowKey(table, row): jsonDecode(jsonEncode(_cells(table, row))) as Row,
    };
    for (final MapEntry(key: key, value: cells) in here.entries) {
      final was = known[key] as Row?;
      final isThere = was != null && _isThere(was);
      final old = isThere ? was['c']! as Row : const <String, Object?>{};
      final set = {
        for (final column in {...old.keys, ...cells.keys})
          if (!_same(old[column], cells[column])) column: cells[column],
      };
      if (isThere && set.isEmpty) continue;
      if (isThere) {
        found.add({'t': table, 'k': key, 'at': at, 'set': set});
        continue;
      }
      bool isDefault(MapEntry<String, Object?> cell) => _isDefault(tables, table, cell.key, cell.value);
      found.add({
        't': table,
        'k': key,
        'at': at,
        'add': true,
        'set': Map.fromEntries(cells.entries.where((cell) => !isDefault(cell))),
        'base': Map.fromEntries(cells.entries.where(isDefault)),
      });
    }
    for (final MapEntry(:key, :value) in known.entries) {
      if (_isThere(value! as Row) && !here.containsKey(key)) {
        found.add({'t': table, 'k': key, 'at': at, 'gone': true});
      }
    }
  }
  found.forEach(state._take);
  return found;
}

/// Merges other devices' changes into [tables]. True when anything here changed. Taking the same change twice changes
/// nothing, so reading the server again from a little earlier is safe.
bool mergeChanges(DeviceTables tables, SyncState state, List<Row> changes) {
  final touched = <(String, String)>{};
  for (final change in changes) {
    state._saw(change['at']! as String);
    if (state._take(change)) touched.add((change['t']! as String, change['k']! as String));
  }
  for (final (table, key) in touched) {
    _show(tables, table, key, state._table(table)[key]! as Row);
  }
  return touched.isNotEmpty;
}

/// Makes the row in [tables] what is known about it.
void _show(DeviceTables tables, String table, String key, Row known) {
  final rowIs = _rowIs(table);
  final values = jsonDecode(key) as List;
  final here = tables.find(table, {for (var i = 0; i < rowIs.length; i++) rowIs[i]: values[i]});
  if (!_isThere(known)) {
    // What belongs to the row goes too, as it went on the device that removed it.
    if (here != null) tables.delete(table, (row) => identical(row, here));
    return;
  }
  final row = _row(table, known['c']! as Row);
  if (here != null) {
    here.addAll(row);
    return;
  }
  if (tables.add(table, row) != null) return;
  // Two devices made one thing, such as a category of the same name, with two ids. Both keep the smaller id, and what
  // pointed at the other follows. The other is then removed, and that change travels too.
  final other = tables.clash(table, row)!;
  final (keep, drop) = '${row['id']}'.compareTo('${other['id']}') < 0 ? (row, other) : (other, row);
  _pointAt(tables, drop['id'], keep['id']);
  if (identical(keep, row)) {
    tables[table].remove(other);
    tables.add(table, row);
  }
}

/// Replaces the id [from] with [to] wherever a row names it. An id is never anything else, so this is safe.
// ponytail: goes through every table, which is fine for the rare clash. A row that then repeats another stays.
void _pointAt(DeviceTables tables, Object? from, Object? to) {
  for (final table in columns.keys) {
    for (final row in tables[table]) {
      for (final column in row.keys.where((c) => c != 'id' && row[c] == from).toList()) {
        row[column] = to;
      }
    }
  }
}

/// Whether [value] is what the database puts in [column] when nobody gives one.
bool _isDefault(DeviceTables tables, String table, String column, Object? value) => switch (columns[table]![column]) {
  null => value == null && columns[table]!.containsKey(column),
  'person' => value == tables.person,
  'id' || 'now' || 'today' || 'unknown' => false,
  final json => _same(jsonDecode(json), value),
};

/// The columns that say which row it is: its id, or what may appear only once.
List<String> _rowIs(String table) => columns[table]!.containsKey('id') ? const ['id'] : onlyOnce[table]!.first;

String _rowKey(String table, Row row) => jsonEncode([for (final column in _rowIs(table)) row[column]]);

/// What a correction marks as corrected is a set, so each mark is its own column: two devices that correct different
/// things of one entry both keep theirs.
Row _cells(String table, Row row) => table != 'corrections'
    ? row
    : {
        for (final MapEntry(:key, :value) in row.entries)
          if (key != 'changed') key: value,
        for (final mark in [...?(row['changed'] as List?)]) 'changed:$mark': true,
      };

Row _row(String table, Row cells) => table != 'corrections'
    ? Map.of(cells)
    : {
        for (final MapEntry(:key, :value) in cells.entries)
          if (!key.startsWith('changed:')) key: value,
        'changed': [
          for (final MapEntry(:key, :value) in cells.entries)
            if (key.startsWith('changed:') && value == true) key.substring('changed:'.length),
        ]..sort(),
      };

bool _same(Object? a, Object? b) =>
    a is List || a is Map || b is List || b is Map ? jsonEncode(a) == jsonEncode(b) : a == b;
