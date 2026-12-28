import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sumbeam/kept/phone_copy_kind.dart';
import 'package:sumbeam/local/device_calls.dart';
import 'package:sumbeam/lock/kept_on_phone.dart';
import 'package:sumbeam/server/server_calls.dart';

/// Everything here is invented.
const _sms =
    'Payment of Tk 30.00 to Sample Charity-1-RM00000 is successful. Balance Tk 303.27. TrxID AAA1BBB2CC at 10/12/2026 16:00';

void main() {
  late List<String> asked;
  late CopyWhileOpen copy;

  DeviceCalls device() {
    final kept = KeptWhileOpen();
    final calls = DeviceCalls(
      address: 'https://example.supabase.co',
      publicKey: 'public',
      kept: kept,
      copy: copy,
      client: MockClient((request) async {
        asked.add('${request.method} ${request.url.path}');
        final body = switch (request.url.path) {
          '/auth/v1/user' => {'id': '00000000-0000-4000-8000-000000000001'},
          '/functions/v1/gmail/finish' => {'email': 'someone@example.com', 'refreshToken': 'long-google-key'},
          '/functions/v1/gmail/start' => {'url': 'https://accounts.google.com/o'},
          _ => null,
        };
        return http.Response(jsonEncode(body ?? {'error': 'not_found'}), body == null ? 404 : 200);
      }),
    );
    calls.startSignIn({'access_token': 'short', 'refresh_token': 'long', 'expires_in': 3600});
    return calls;
  }

  setUp(() {
    asked = [];
    copy = CopyWhileOpen();
  });

  test('a save stays on the device, is locked in its copy, and is there after a restart', () async {
    final row = {'id': '00000000-0000-4000-8000-0000000000a1', 'name': 'Cash', 'type': 'cash'};
    await device().post('/rest/v1/rpc/save_changes', {
      'changes': [
        {'do': 'add', 'table': 'accounts', 'row': row},
      ],
    });
    final again = await device().get('/rest/v1/accounts?select=id,name') as List;
    expect(again, [
      {'id': row['id'], 'name': 'Cash'},
    ]);
    expect(asked.where((a) => !a.startsWith('POST /auth') && a != 'GET /auth/v1/user'), isEmpty);
  });

  test('a pasted SMS asks about its new account, and the same one again is the same message', () async {
    final calls = device();
    final first = (await calls.post('/functions/v1/sms/paste', {'text': _sms}) as Map)['message'];
    expect(first, isA<String>());
    expect((await calls.post('/functions/v1/sms/paste', {'text': _sms}) as Map)['message'], first);
    final questions = await calls.get('/rest/v1/questions?select=type,detail') as List;
    expect(questions.map((q) => (q as Map)['type']), contains('new_account'));
    final why = await calls.get('/functions/v1/gmail/message?id=$first') as Map;
    expect(why['channel'], 'sms');
    expect(why['text'], contains('Sample Charity'));
  });

  test('a message read with older rules is read again, and keeps its pieces as plain JSON', () async {
    await device().post('/functions/v1/sms/paste', {'text': _sms});
    final kept = jsonDecode((await copy.read('device'))!) as Map<String, Object?>;
    Map<String, Object?> reading() =>
        (((kept['tables']! as Map)['rows'] as Map)['readings'] as List).single as Map<String, Object?>;
    reading()
      ..['reader_version'] = 0
      ..['pieces'] = null;
    await copy.write('device', jsonEncode(kept));
    await device().post('/functions/v1/gmail/rebuild');
    final again = jsonDecode((await copy.read('device'))!) as Map<String, Object?>;
    final row = (((again['tables']! as Map)['rows'] as Map)['readings'] as List).single as Map;
    expect(row['reader_version'], greaterThan(0));
    expect((jsonDecode(row['pieces'] as String) as List).first, containsPair('what', isA<String>()));
  });

  test('Gmail’s key is kept on the device, never on the server, and goes when Gmail is turned off', () async {
    final calls = device();
    await calls.post('/functions/v1/gmail/start', {'choice': 'month'});
    await calls.post('/functions/v1/gmail/finish', {'code': 'c', 'state': 's'});
    expect(await calls.get('/functions/v1/gmail/status'), {
      'connection': {'email': 'someone@example.com', 'synced_to': null, 'last_error': null},
    });
    expect(((await calls.get('/functions/v1/gmail/start-day') as Map)['start'] as Map)['choice'], 'month');
    expect(await copy.read('device'), contains('long-google-key'));
    await calls.post('/functions/v1/gmail/disconnect');
    expect(await calls.get('/functions/v1/gmail/status'), {'connection': null});
    expect(await copy.read('device'), isNot(contains('long-google-key')));
    // Ending the key at Google can end the server's key too, while the server still reads Mahin's Gmail.
    expect(asked, isNot(contains('POST /revoke')));
  });

  test('the Shortcut’s key on the live server is never replaced or stopped from the device', () async {
    final calls = device();
    await expectLater(calls.post('/functions/v1/sms/key'), throwsA(isA<ServerSaidNo>()));
    expect(await calls.post('/functions/v1/sms/stop'), {'ok': true});
    expect(asked.where((call) => call.contains('/sms/')), isEmpty);
  });

  test('a call it doesn’t know is refused here, not sent to the server', () async {
    await expectLater(device().post('/functions/v1/gmail/something'), throwsA(isA<ServerSaidNo>()));
    expect(asked, isNot(contains('POST /functions/v1/gmail/something')));
  });
}
