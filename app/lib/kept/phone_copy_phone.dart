import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

import '../local/columns.dart';
import '../lock/kept_on_phone.dart';
import '../recovery/locked_key.dart';
import 'phone_copy_kind.dart';

PhoneCopy phoneCopy(KeptOnPhone kept) =>
    PhoneDatabase(kept, folder: () async => (await getApplicationSupportDirectory()).path);

/// A locked SQLCipher database in the app's own folder, with the same tables and columns as our server
/// (`local/columns.dart`, D6). Each value is kept as JSON, so it comes back exactly as it went in.
///
/// Its key is made from the person's data key (`recovery/locked_key.dart`), which the iPhone's Keychain or Android's
/// Keystore keeps. So the file opens on a device that has the data key, also from a backup, and nowhere else.
class PhoneDatabase implements PhoneCopy, KeepsTables {
  PhoneDatabase(this._kept, {required this._folder});

  final KeptOnPhone _kept;
  final Future<String> Function() _folder;

  /// The key the file is locked with now. Kept too, in case Sumbeam closes while the file changes key.
  static const _keyName = 'database-key';
  static const _file = 'sumbeam.db';

  /// Holds the small things, such as the device's sync state and the copy for opening without internet.
  static const _texts = 'kept_texts';
  static const _device = 'device';
  static const _notADatabase = 26;

  Database? _open;
  String? _lockedWith;

  /// What each table held when last written, so a table that didn't change isn't written again.
  final _written = <String, String>{};

  Future<String> _keyFromDataKey() async {
    final key = await Hkdf(
      hmac: Hmac.sha256(),
      outputLength: 32,
    ).deriveKey(secretKey: SecretKey(dataKeyIn(_kept)), nonce: const [], info: utf8.encode('sumbeam phone database'));
    return [for (final byte in await key.extractBytes()) byte.toRadixString(16).padLeft(2, '0')].join();
  }

  Future<Database> _database() async {
    final (folder, wanted) = (await _folder(), await _keyFromDataKey());
    // A new data key, made here or from another device, is stored before the file is locked with it.
    await _kept.saved();
    final database = _open ??= _openFile('$folder/$_file', wanted);
    if (_lockedWith != wanted) {
      // The data key came from another device: the file is locked with it now.
      database.execute("pragma rekey = \"x'$wanted'\"");
      _lockedWith = wanted;
    }
    // Also tells `dataKeyIn` that this device had a data key.
    if (_kept.read(_keyName) != wanted) {
      _kept.write(_keyName, wanted);
      await _kept.saved();
    }
    return database;
  }

  Database _openFile(String path, String wanted) {
    for (final key in {_kept.read(_keyName), wanted}.nonNulls) {
      final database = sqlite3.open(path);
      try {
        database.execute("pragma key = \"x'$key'\"");
        // Plain SQLite would write the file unlocked.
        if (database.select('pragma cipher_version').isEmpty) throw StateError('SQLCipher is missing');
        database.select('select count(*) from sqlite_master'); // fails when the key is wrong
        _lockedWith = key;
        _makeTables(database);
        return database;
      } on SqliteException catch (problem) {
        database.close();
        // Only a wrong key says "not a database". Anything else, such as a file the phone keeps shut until it is
        // unlocked, is tried again later, and the file stays as it is.
        if (problem.resultCode != _notADatabase) rethrow;
      } catch (_) {
        database.close();
        rethrow;
      }
    }
    // Damaged, or locked with a key that is gone. It is set aside, not deleted, and a new one starts. The other devices
    // have what was synced.
    final file = File(path);
    if (file.existsSync()) file.renameSync('$path.unopened');
    return _openFile(path, wanted);
  }

  static void _makeTables(Database database) {
    for (final MapEntry(key: table, value: known) in columns.entries) {
      database.execute('create table if not exists "$table" (${known.keys.map((c) => '"$c"').join(', ')})');
      // A column a newer migration added.
      final have = {for (final row in database.select('pragma table_info("$table")')) row['name']};
      for (final column in known.keys.where((c) => !have.contains(c))) {
        database.execute('alter table "$table" add column "$column"');
      }
    }
    database.execute('create table if not exists $_texts (name text primary key, value text not null)');
  }

  @override
  Future<String?> read(String name) async {
    try {
      final found = (await _database()).select('select value from $_texts where name = ?', [name]);
      return found.firstOrNull?['value'] as String?;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<bool> write(String name, String text) async {
    try {
      (await _database()).execute('insert or replace into $_texts values (?, ?)', [name, text]);
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  // A failed read throws, never gives null: starting empty could later write over what is kept.
  Future<Map<String, Object?>?> readTables() async {
    final database = await _database();
    final found = database.select('select value from $_texts where name = ?', [_device]);
    final text = found.firstOrNull?['value'] as String?;
    if (text == null) return null;
    final state = jsonDecode(text) as Map<String, Object?>;
    final person = state.remove('person');
    return {
      ...state,
      'tables': {
        'person': person,
        'rows': {
          for (final MapEntry(key: table, value: known) in columns.entries)
            table: [
              for (final row in database.select('select ${known.keys.map((c) => '"$c"').join(', ')} from "$table"'))
                {
                  for (final column in known.keys)
                    column: switch (row[column]) {
                      final String value => jsonDecode(value),
                      _ => null,
                    },
                },
            ],
        },
      },
    };
  }

  // ponytail: a changed table is written again whole. Fine for a person's few thousand rows; write only the changed
  // rows if saving gets slow.
  @override
  Future<bool> writeTables(Map<String, Object?> whole) async {
    final Database database;
    try {
      database = await _database();
    } catch (_) {
      return false;
    }
    final tables = whole['tables']! as Map<String, Object?>;
    final rows = tables['rows']! as Map<String, Object?>;
    final changed = <String, String>{};
    database.execute('begin');
    try {
      for (final MapEntry(key: table, value: known) in columns.entries) {
        final list = (rows[table] as List?) ?? const [];
        final text = jsonEncode(list);
        if (_written[table] == text) continue;
        database.execute('delete from "$table"');
        final add = database.prepare(
          'insert into "$table" (${known.keys.map((c) => '"$c"').join(', ')}) '
          'values (${List.filled(known.length, '?').join(', ')})',
        );
        for (final row in list.cast<Map<String, Object?>>()) {
          add.execute([for (final column in known.keys) row[column] == null ? null : jsonEncode(row[column])]);
        }
        add.close();
        changed[table] = text;
      }
      final state = {...whole, 'person': tables['person']}..remove('tables');
      database.execute('insert or replace into $_texts values (?, ?)', [_device, jsonEncode(state)]);
      database.execute('commit');
      _written.addAll(changed);
      return true;
    } catch (_) {
      database.execute('rollback');
      return false;
    }
  }

  @override
  Future<void> forget() async {
    _open?.close();
    _open = _lockedWith = null;
    _written.clear();
    _kept.remove(_keyName);
    final file = File('${await _folder()}/$_file');
    if (file.existsSync()) file.deleteSync();
  }
}
