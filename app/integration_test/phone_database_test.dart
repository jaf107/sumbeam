import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:sumbeam/kept/phone_copy_phone.dart';
import 'package:sumbeam/local/device_calls.dart';
import 'package:sumbeam/lock/kept_on_phone.dart';
import 'package:sumbeam/recovery/locked_key.dart';

/// Runs the phone's database on a real phone, with invented data. `app/README.md` says how.
/// The keys stay in memory, so the phone's own Keychain is never touched.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  test('the phone keeps a save locked, and a restart reads it back', () async {
    final folder = Directory('${(await getApplicationSupportDirectory()).path}/test-phone-database')
      ..createSync(recursive: true);
    final kept = KeptWhileOpen()..write(dataKeyName, base64Encode(newDataKey()));
    DeviceCalls device() => DeviceCalls(
      address: 'https://example.supabase.co',
      publicKey: 'public',
      kept: kept,
      copy: PhoneDatabase(kept, folder: () async => folder.path),
      client: MockClient((_) async => http.Response(jsonEncode({'id': '00000000-0000-4000-8000-000000000001'}), 200)),
    )..startSignIn({'access_token': 'short', 'refresh_token': 'long', 'expires_in': 3600});

    // A release build prints nothing, so the result is written where `xcrun devicectl device copy from` can fetch it.
    final result = File('${folder.parent.path}/phone-test-result.txt');
    try {
      await device().post('/rest/v1/rpc/save_changes', {
        'changes': [
          {
            'do': 'add',
            'table': 'accounts',
            'row': {'name': 'Invented Cash', 'type': 'cash'},
          },
        ],
      });
      expect(await device().get('/rest/v1/accounts?select=name'), [
        {'name': 'Invented Cash'},
      ]);
      final file = File('${folder.path}/sumbeam.db');
      expect(utf8.decode(file.readAsBytesSync(), allowMalformed: true), isNot(contains('Invented Cash')));
      final opened = sqlite3.open(file.path);
      expect(opened.select('pragma cipher_version'), isNotEmpty);
      expect(() => opened.select('select * from accounts'), throwsA(isA<SqliteException>()));
      opened.close();
      result.writeAsStringSync('passed');
    } catch (problem, stack) {
      result.writeAsStringSync('failed: $problem\n$stack');
      rethrow;
    } finally {
      folder.deleteSync(recursive: true);
    }
  });
}
