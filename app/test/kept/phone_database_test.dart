import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:sumbeam/kept/phone_copy_phone.dart';
import 'package:sumbeam/local/device_calls.dart';
import 'package:sumbeam/lock/kept_on_phone.dart';
import 'package:sumbeam/recovery/locked_key.dart';

import '../small_supabase.dart';

/// Everything here is invented.
const _sms =
    'Payment of Tk 30.00 to Sample Charity-1-RM00000 is successful. Balance Tk 303.27. TrxID AAA1BBB2CC at 10/12/2026 16:00';
const _cash = {'id': '00000000-0000-4000-8000-0000000000a1', 'name': 'Invented Cash', 'type': 'cash'};

void main() {
  late Directory folder;
  late KeptOnPhone kept;

  /// The phone's database, as Sumbeam opens it after each start.
  PhoneDatabase database([Directory? other]) => PhoneDatabase(kept, folder: () async => (other ?? folder).path);

  DeviceCalls device({PhoneDatabase? copy, String? address}) {
    final calls = DeviceCalls(
      address: address ?? 'https://example.supabase.co',
      publicKey: 'public',
      kept: kept,
      copy: copy ?? database(),
      client: address != null
          ? null
          : MockClient(
              (request) async => http.Response(jsonEncode({'id': '00000000-0000-4000-8000-000000000001'}), 200),
            ),
    );
    if (address == null) calls.startSignIn({'access_token': 'short', 'refresh_token': 'long', 'expires_in': 3600});
    return calls;
  }

  Future<void> save(DeviceCalls device, String what, String table, Map<String, Object?> row) =>
      device.post('/rest/v1/rpc/save_changes', {
        'changes': [
          {'do': what, 'table': table, 'row': row},
        ],
      });

  Future<List<Object?>> accounts(DeviceCalls device) async => await device.get('/rest/v1/accounts?select=name') as List;

  File file() => File('${folder.path}/sumbeam.db');

  setUp(() {
    folder = Directory.systemTemp.createTempSync('sumbeam-phone-');
    kept = KeptWhileOpen()..write(dataKeyName, base64Encode(newDataKey()));
  });
  tearDown(() => folder.deleteSync(recursive: true));

  test('the file can’t be read without the key', () async {
    await save(device(), 'add', 'accounts', _cash);
    expect(utf8.decode(file().readAsBytesSync(), allowMalformed: true), isNot(contains('Invented Cash')));
    for (final key in [null, '00' * 32]) {
      final opened = sqlite3.open(file().path);
      if (key != null) opened.execute("pragma key = \"x'$key'\"");
      expect(() => opened.select('select * from accounts'), throwsA(isA<SqliteException>()));
      opened.close();
    }
  });

  test('a save is kept in the same tables as the server, and is there after a restart', () async {
    await save(device(), 'add', 'accounts', _cash);
    expect(await accounts(device()), [
      {'name': 'Invented Cash'},
    ]);
    final copy = database();
    expect(((await copy.readTables())!['tables']! as Map)['person'], '00000000-0000-4000-8000-000000000001');
    expect(await copy.write('money', 'invented'), isTrue);
    expect(await database().read('money'), 'invented');
  });

  test('a rebuild is kept, and a restart reads it back', () async {
    final first = device();
    await first.post('/functions/v1/sms/paste', {'text': _sms});
    await first.post('/functions/v1/gmail/rebuild');
    final again = device();
    final readings = await again.get('/rest/v1/readings?select=reader_version,pieces') as List;
    expect((readings.single as Map)['reader_version'], greaterThan(0));
    final questions = await again.get('/rest/v1/questions?select=type') as List;
    expect(questions.map((q) => (q as Map)['type']), contains('new_account'));
  });

  test('a new data key from another device locks the file with it, and the old one opens nothing', () async {
    final copy = database();
    await save(device(copy: copy), 'add', 'accounts', _cash);
    final old = kept.read(dataKeyName)!;
    kept.write(dataKeyName, base64Encode(newDataKey()));
    expect(await copy.write('money', 'invented'), isTrue);
    expect(await accounts(device()), [
      {'name': 'Invented Cash'},
    ]);
    // The key it is locked with now is made from the new data key, so the old one can't be used any more.
    kept
      ..write(dataKeyName, old)
      ..remove('database-key');
    expect(await accounts(device()), isEmpty);
    expect(File('${file().path}.unopened').existsSync(), isTrue);
  });

  test('a file that can’t be opened yet is left as it is, and nothing starts empty', () async {
    await save(device(), 'add', 'accounts', _cash);
    // As the phone keeps the file shut until it is unlocked.
    Process.runSync('chmod', ['000', file().path]);
    final calls = device();
    await expectLater(accounts(calls), throwsA(isA<SqliteException>()));
    expect(File('${file().path}.unopened').existsSync(), isFalse);
    Process.runSync('chmod', ['600', file().path]);
    expect(await accounts(calls), [
      {'name': 'Invented Cash'},
    ]);
  });

  test('nothing is locked with a data key the phone hasn’t stored', () async {
    kept = _NotStored()..write(dataKeyName, base64Encode(newDataKey()));
    await expectLater(database().readTables(), throwsStateError);
    expect(file().existsSync(), isFalse);
  });

  test('forgetting removes the file', () async {
    final copy = database();
    await save(device(copy: copy), 'add', 'accounts', _cash);
    await copy.forget();
    expect(file().existsSync(), isFalse);
    expect(await accounts(device()), isEmpty);
  });

  group('sync', () {
    late SmallSupabase supabase;
    setUp(() async => supabase = await SmallSupabase.start(8772));
    tearDown(() => supabase.stop());

    test('a device takes in what another device saved, and keeps it after a restart', () async {
      kept.write('sign-in', 'long');
      final laptopFolder = folder.createTempSync('laptop');
      final phone = device(address: supabase.address);
      final laptop = device(address: supabase.address, copy: database(laptopFolder));
      await save(phone, 'add', 'accounts', _cash);
      await phone.syncAcrossDevices(on: true);
      await laptop.syncAcrossDevices(on: true);
      final restarted = device(address: supabase.address, copy: database(laptopFolder));
      expect(await restarted.isSyncing(), isTrue);
      expect(await accounts(restarted), [
        {'name': 'Invented Cash'},
      ]);
    });
  });
}

/// Like a Keychain that didn't take a write.
class _NotStored extends KeptWhileOpen {
  @override
  Future<void> saved() async => throw StateError('not stored');
}
