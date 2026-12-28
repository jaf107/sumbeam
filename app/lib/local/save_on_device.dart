import 'dart:convert';

import '../loading/rows.dart';
import 'columns.dart';
import 'device_tables.dart';

/// Which columns say what row a change is about, as in the database's `save_changes`.
const _rowIs = {
  'accounts': ['id'], 'balances': ['id'], 'entries': ['id'], 'corrections': ['entry_id'], //
  'entry_categories': ['entry_id'], 'shops': ['name'], 'categories': ['name'], 'investments': ['id'],
  'investment_moves': ['id'], 'investment_values': ['investment_id', 'checked_on'], 'expected': ['id'],
  'card_bills': ['card_id', 'billed_on', 'currency'], 'card_fee_rules': ['id'], 'card_fee_years': ['id'],
  'card_fee_choices': ['entry_id'], 'settings': ['user_id'], 'questions': ['id'],
};

/// Saves everything one tap changed, the same way the database's `save_changes` does. Each change is
/// `{do, table, row}`, with `do` one of `add`, `put` and `delete`. Either all of it is saved or none of it.
void saveOnDevice(DeviceTables tables, List<Row> changes) {
  final before = jsonDecode(jsonEncode(tables.toJson())) as Row;
  try {
    for (final change in changes) {
      _saveOne(tables, change['do']! as String, change['table']! as String, Map.of(change['row']! as Row));
    }
  } catch (_) {
    _putBack(tables, before);
    rethrow;
  }
}

void _saveOne(DeviceTables tables, String what, String table, Row given) {
  final rowIs = _rowIs[table];
  if (rowIs == null) throw ArgumentError('unknown table');
  // Categories go by name, because two phones may add the same one at the same time.
  if (given.containsKey('category')) {
    final name = given.remove('category') as String?;
    if (name != null) tables.add('categories', {'name': name});
    given['category_id'] = name == null ? null : tables.find('categories', {'name': name})?['id'];
  }
  // Only real columns, and never the owner: that is always the person on this device.
  final known = columns[table]!;
  given.removeWhere((column, _) => column == 'user_id' || !known.containsKey(column));
  if (given.isEmpty) throw ArgumentError('nothing to change');

  switch (what) {
    case 'delete':
      tables.delete(table, (row) => given.entries.every((e) => _same(row[e.key], e.value)));
    case 'add':
      tables.add(table, given);
    case 'put':
      if (table == 'settings') given['user_id'] = tables.person;
      final key = {for (final column in rowIs) column: given[column]};
      final found = tables[table].where((row) => key.entries.every((e) => _same(row[e.key], e.value))).toList();
      final onlyKey = given.keys.every(rowIs.contains);
      for (final row in found) {
        for (final MapEntry(key: column, value: value) in given.entries) {
          if (rowIs.contains(column) && !onlyKey) continue;
          // What was corrected before stays corrected.
          row[column] = table == 'corrections' && column == 'changed'
              ? {...?(row['changed'] as List?), ...?(value as List?)}.toList()
              : value;
        }
      }
      if (found.isEmpty && table != 'questions') {
        if (tables.add(table, given) == null) throw StateError('That row is there already');
      }
    default:
      throw ArgumentError('unknown change');
  }
}

bool _same(Object? a, Object? b) => a is List && b is List ? '$a' == '$b' : a == b;

void _putBack(DeviceTables tables, Map<String, Object?> before) {
  final kept = DeviceTables.fromJson(before);
  for (final table in columns.keys) {
    tables[table]
      ..clear()
      ..addAll(kept[table]);
  }
}
