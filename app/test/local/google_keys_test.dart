import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sumbeam/kept/phone_copy_kind.dart';
import 'package:sumbeam/local/device_calls.dart';
import 'package:sumbeam/local/google_keys.dart';
import 'package:sumbeam/lock/kept_on_phone.dart';
import 'package:sumbeam/server/server.dart';
import 'package:sumbeam/server/server_calls.dart';

/// Everything here is invented: the client id, the keys and the address.
const _client = '123-abc.apps.googleusercontent.com';

void main() {
  late List<http.Request> asked;
  late CopyWhileOpen copy;
  late KeptOnPhone kept;

  /// What Google's token address answers.
  late http.Response Function(Map<String, String> asked) token;

  final mock = MockClient((request) async {
    asked.add(request);
    return switch ('${request.url.host}${request.url.path}') {
      'oauth2.googleapis.com/token' => token(request.bodyFields),
      'oauth2.googleapis.com/revoke' => http.Response('', 200),
      'gmail.googleapis.com/gmail/v1/users/me/profile' => http.Response('{"emailAddress": "someone@example.com"}', 200),
      'gmail.googleapis.com/gmail/v1/users/me/messages' => http.Response('{}', 200),
      'example.supabase.co/rest/v1/rates' => http.Response('[]', 200),
      'example.supabase.co/auth/v1/user' => http.Response('{"id": "00000000-0000-4000-8000-000000000001"}', 200),
      'example.supabase.co/functions/v1/gmail/start' => http.Response('{"url": "https://accounts.google.com/o"}', 200),
      'example.supabase.co/functions/v1/gmail/finish' => http.Response(
        '{"email": "someone@example.com", "refreshToken": "server-client-key"}',
        200,
      ),
      _ => http.Response('{"error": "not_found"}', 404),
    };
  });

  /// A guest's iPhone, or a signed-in one once the guest label is gone. With [client] null, it is the web's way.
  DeviceCalls device({String? client = _client}) {
    final calls = DeviceCalls(
      address: 'https://example.supabase.co',
      publicKey: 'public',
      kept: kept,
      copy: copy,
      client: mock,
      google: client == null ? null : GoogleKeys(client, mock),
    );
    if (kept.read(ServerCalls.guestName) == null) {
      calls.startSignIn({'access_token': 'short', 'refresh_token': 'long', 'expires_in': 3600});
    }
    return calls;
  }

  /// Opens Google's page and comes back with its answer, as RealServer does.
  Future<Map<String, String>> connect({String code = 'one-time-code'}) async {
    final url = Uri.parse(
      (await device().post('/functions/v1/gmail/start', {'choice': 'month'}) as Map)['url'] as String,
    );
    final state = url.queryParameters['state']!;
    await device().post('/functions/v1/gmail/finish', {'code': code, 'state': state});
    return url.queryParameters;
  }

  setUp(() {
    asked = [];
    copy = CopyWhileOpen();
    kept = KeptWhileOpen()..write(ServerCalls.guestName, 'guest-label');
    token = (asked) => http.Response(
      jsonEncode({
        'access_token': 'short-google-key',
        'expires_in': 3599,
        if (asked['grant_type'] == 'authorization_code') ...{
          'refresh_token': 'long-google-key',
          'scope': GoogleKeys.scope,
        },
      }),
      200,
    );
  });

  test('a guest connects Gmail straight with Google, with PKCE and no secret, and no call to our server', () async {
    final page = await connect();
    expect(page['client_id'], _client);
    expect(page['redirect_uri'], 'com.googleusercontent.apps.123-abc:/oauth2redirect');
    expect(page['scope'], GoogleKeys.scope);
    expect(page['code_challenge_method'], 'S256');
    final swap = asked.singleWhere((r) => r.url.path == '/token').bodyFields;
    expect(swap.keys, isNot(contains('client_secret')));
    expect(swap, containsPair('code', 'one-time-code'));
    final challenge = await Sha256().hash(ascii.encode(swap['code_verifier']!));
    expect(base64Url.encode(challenge.bytes).replaceAll('=', ''), page['code_challenge']);
    expect(await device().get('/functions/v1/gmail/status'), {
      'connection': {'email': 'someone@example.com', 'synced_to': null, 'last_error': null},
    });
    expect(asked.where((r) => r.url.host == 'example.supabase.co' && r.url.path != '/rest/v1/rates'), isEmpty);
  });

  test('only the answer to the page this device opened is taken', () async {
    await device().post('/functions/v1/gmail/start', {'choice': 'month'});
    await expectLater(
      device().post('/functions/v1/gmail/finish', {'code': 'c', 'state': 'someone-elses'}),
      throwsA(isA<ServerSaidNo>().having((no) => no.why, 'why', 'expired')),
    );
    expect(asked.where((r) => r.url.path == '/token'), isEmpty);
  });

  test('without the box for reading emails ticked, nothing is connected', () async {
    token = (_) => http.Response('{"access_token": "a", "refresh_token": "r", "scope": "email"}', 200);
    await expectLater(connect(), throwsA(isA<ServerSaidNo>().having((no) => no.why, 'why', 'permission_missing')));
    expect(await device().get('/functions/v1/gmail/status'), {'connection': null});
  });

  test('the key is renewed straight at Google, and a key Google ended asks to connect again', () async {
    await connect();
    await device().post('/functions/v1/gmail/sync');
    final renew = asked.where((r) => r.url.path == '/token').last.bodyFields;
    expect(renew, {'client_id': _client, 'grant_type': 'refresh_token', 'refresh_token': 'long-google-key'});
    token = (_) => http.Response('{"error": "invalid_grant"}', 400);
    await expectLater(device().post('/functions/v1/gmail/sync'), throwsA(isA<ServerSaidNo>()));
    expect(((await device().get('/functions/v1/gmail/status') as Map)['connection'] as Map)['last_error'], 'reconnect');
  });

  test('a key from our server’s Google client asks to connect again, and is never ended at Google', () async {
    kept.remove(ServerCalls.guestName);
    final web = device(client: null);
    await web.post('/functions/v1/gmail/start', {'choice': 'month'});
    await web.post('/functions/v1/gmail/finish', {'code': 'c', 'state': 's'});
    asked.clear();
    await expectLater(device().post('/functions/v1/gmail/sync'), throwsA(isA<ServerSaidNo>()));
    await device().post('/functions/v1/gmail/disconnect');
    expect(asked.where((r) => r.url.host == 'oauth2.googleapis.com'), isEmpty);
  });

  test('a build without the client id says so', () async {
    await expectLater(
      device(client: '').post('/functions/v1/gmail/start', {'choice': 'month'}),
      throwsA(isA<ServerProblem>().having((p) => p.message, 'message', 'Gmail isn’t set up in this build.')),
    );
  });
}
