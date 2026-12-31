import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sumbeam/kept/phone_copy_kind.dart';
import 'package:sumbeam/local/device_calls.dart';
import 'package:sumbeam/lock/kept_on_phone.dart';
import 'package:sumbeam/saving/change.dart';
import 'package:sumbeam/server/server_calls.dart';

/// Everything here is invented.
const _sms =
    'Payment of Tk 30.00 to Sample Charity-1-RM00000 is successful. Balance Tk 303.27. TrxID AAA1BBB2CC at 10/12/2026 16:00';

void main() {
  late List<String> asked;
  late CopyWhileOpen copy;

  /// What Google answers when it is asked to end a key. Null is no internet.
  http.Response? google;

  /// Who our server says is signed in.
  var user = <String, Object?>{'id': '00000000-0000-4000-8000-000000000001'};

  /// The rows of the `rates` table on our server.
  var rates = <Map<String, Object?>>[];

  DeviceCalls device({KeptOnPhone? keeps, bool signedIn = true}) {
    final kept = keeps ?? KeptWhileOpen();
    final calls = DeviceCalls(
      address: 'https://example.supabase.co',
      publicKey: 'public',
      kept: kept,
      copy: copy,
      client: MockClient((request) async {
        asked.add('${request.method} ${request.url.path}');
        if (request.url.host == 'oauth2.googleapis.com') {
          expect(request.bodyFields, {'token': 'long-google-key'});
          return google ?? (throw http.ClientException('no internet'));
        }
        final query = request.url.queryParameters;
        final body = switch (request.url.path) {
          '/rest/v1/rates' =>
            rates
                .where(
                  (r) => !query.containsKey('day') || (r['day']! as String).compareTo(query['day']!.substring(4)) >= 0,
                )
                .skip(int.parse(query['offset']!))
                .take(int.parse(query['limit']!))
                .toList(),
          '/auth/v1/user' => user,
          '/auth/v1/signup' => {'access_token': 'anon', 'refresh_token': 'anon-long', 'expires_in': 3600},
          '/functions/v1/gmail/finish' => {'email': 'someone@example.com', 'refreshToken': 'long-google-key'},
          '/functions/v1/gmail/start' => {'url': 'https://accounts.google.com/o'},
          '/functions/v1/gmail/download' => {
            'tables': {
              'accounts': [
                {
                  'id': '00000000-0000-4000-8000-0000000000a2',
                  'user_id': '00000000-0000-4000-8000-000000000001',
                  'name': 'Bank A',
                  'type': 'bank',
                  'status': 'open',
                  'created_at': '2026-12-01T00:00:00+00:00',
                },
              ],
            },
            'unreadable': 0,
          },
          _ => null,
        };
        return http.Response(jsonEncode(body ?? {'error': 'not_found'}), body == null ? 404 : 200);
      }),
    );
    if (signedIn) calls.startSignIn({'access_token': 'short', 'refresh_token': 'long', 'expires_in': 3600});
    return calls;
  }

  setUp(() {
    asked = [];
    rates = [];
    user = {'id': '00000000-0000-4000-8000-000000000001'};
    copy = CopyWhileOpen();
    google = http.Response("", 200);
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
    // Only sign-in, and the day's rates, which are the same for everyone.
    expect(
      asked.where((a) => !a.startsWith('POST /auth') && a != 'GET /auth/v1/user' && a != 'GET /rest/v1/rates'),
      isEmpty,
    );
  });

  test('the day\'s rates are read once a day, page by page, and kept outside sync', () async {
    rates = [
      for (var i = 0; i < 1001; i++)
        {
          'day': '2026-11-${(i ~/ 40 + 1).toString().padLeft(2, '0')}',
          'currency': 'C${i % 40}',
          'taka': 1,
          'source': 'test',
        },
    ];
    await device().get('/rest/v1/accounts?select=id');
    expect(asked.where((a) => a == 'GET /rest/v1/rates'), hasLength(2));
    await device().get('/rest/v1/accounts?select=id');
    expect(asked.where((a) => a == 'GET /rest/v1/rates'), hasLength(2)); // not again today
    expect(await device().get('/rest/v1/rates?select=day'), hasLength(1001));
  });

  test(
    'a guest keeps everything here, signs in anonymously only for Gmail, and keeps it all with an account',
    () async {
      final kept = KeptWhileOpen()..write(ServerCalls.guestName, 'guest-label');
      var calls = device(keeps: kept, signedIn: false);
      final message = (await calls.post('/functions/v1/sms/paste', {'text': _sms}) as Map)['message'];
      expect(asked, ['GET /rest/v1/rates']); // nothing about the guest, and no sign-in
      user = {'id': '00000000-0000-4000-8000-0000000000ee', 'is_anonymous': true};
      await calls.post('/functions/v1/gmail/start', {});
      expect(asked.sublist(1, 3), ['POST /auth/v1/signup', 'POST /functions/v1/gmail/start']);
      expect(await device(keeps: kept, signedIn: false).get('/rest/v1/messages?select=id'), [
        {'id': message},
      ]);
      // The guest adds an account. The message stays, with the id any device of the account makes for it.
      user = {'id': '00000000-0000-4000-8000-000000000001'};
      calls = device(keeps: kept);
      final moved = await calls.get('/rest/v1/messages?select=id,user_id') as List;
      expect(moved, hasLength(1));
      expect(moved.single, isNot(containsValue(message)));
      expect(kept.read(ServerCalls.guestName), isNull);
      expect(await device(keeps: kept).get('/rest/v1/messages?select=id'), [
        {'id': (moved.single as Map)['id']},
      ]);
    },
  );

  test('a save made of Change objects, as the app sends it, is saved like the server would', () async {
    const row = {'id': '00000000-0000-4000-8000-0000000000a2', 'name': 'Cash', 'type': 'cash'};
    await device().post('/rest/v1/rpc/save_changes', {
      'changes': [const Change.add('accounts', row)],
    });
    expect(await device().get('/rest/v1/accounts?select=id,name'), [
      {'id': row['id'], 'name': 'Cash'},
    ]);
  });

  test('the move fills an empty device once, and never writes over what it keeps', () async {
    await device().moveHere();
    final names = await device().get('/rest/v1/accounts?select=name') as List;
    expect(names, [
      {'name': 'Bank A'},
    ]);
    await expectLater(device().moveHere(), throwsStateError);
    expect(await device().get('/rest/v1/accounts?select=name'), names);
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
    expect(asked, contains('POST /revoke'));
  });

  Future<void> connectAndDisconnect(DeviceCalls calls) async {
    await calls.post('/functions/v1/gmail/start', {'choice': 'month'});
    await calls.post('/functions/v1/gmail/finish', {'code': 'c', 'state': 's'});
    await calls.post('/functions/v1/gmail/disconnect');
  }

  test('a Gmail key disconnected without internet is ended at Google the next time Sumbeam opens', () async {
    google = null;
    await connectAndDisconnect(device());
    expect(await device().get('/functions/v1/gmail/status'), {'connection': null});
    // Still waiting: no internet on that open either.
    expect(await copy.read('device'), contains('long-google-key'));
    google = http.Response('', 200);
    await device().get('/functions/v1/gmail/status');
    expect(await copy.read('device'), isNot(contains('long-google-key')));
  });

  test('a key Google says is already ended goes, and any other answer keeps it for the next try', () async {
    google = http.Response('{"error": "server_error"}', 503);
    await connectAndDisconnect(device());
    expect(await copy.read('device'), contains('long-google-key'));
    google = http.Response('{"error": "invalid_token"}', 400);
    await device().get('/functions/v1/gmail/status');
    expect(await copy.read('device'), isNot(contains('long-google-key')));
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
