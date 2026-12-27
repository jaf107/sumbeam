import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sumbeam/lock/kept_on_phone.dart';
import 'package:sumbeam/server/email_sign_in.dart';
import 'package:sumbeam/server/server.dart';
import 'package:sumbeam/server/server_calls.dart';

/// Plays the server. Each path has an answer: a status and a body.
class FakeServer {
  final kept = KeptWhileOpen();
  final asked = <http.Request>[];
  final answers = <String, (int, Object?)>{
    'otp': (200, {}),
    'verify': (200, keys('short-1', 'long-1')),
    'token': (200, keys('short-2', 'long-2')),
    'accounts': (200, <Object>[]),
    'entries': (200, <Object>[]),
    'logout': (204, null),
  };

  static Map<String, Object> keys(String short, String long, {int seconds = 3600}) => {
    'access_token': short,
    'refresh_token': long,
    'expires_in': seconds,
  };

  /// Runs when a request arrives, before it is answered.
  void Function(http.Request request) onAsked = (_) {};

  late final calls = ServerCalls(
    address: 'https://example.supabase.co',
    publicKey: 'public',
    kept: kept,
    client: MockClient((request) async {
      asked.add(request);
      onAsked(request);
      final (status, body) = answers[request.url.pathSegments.last]!;
      return http.Response(body == null ? '' : jsonEncode(body), status);
    }),
  );
  late final signIn = EmailSignIn(calls);

  List<http.Request> askedFor(String name) => [...asked.where((r) => r.url.pathSegments.last == name)];
}

Matcher says(String words) => throwsA(isA<ServerProblem>().having((p) => p.message, 'message', contains(words)));

void main() {
  late FakeServer server;
  setUp(() => server = FakeServer());

  test('the code signs a new person in, and later requests show who they are', () async {
    await server.signIn.sendCode('someone@example.com');
    final who = await server.signIn.checkCode('someone@example.com', '123456');
    expect(who.isNew, isTrue);
    expect(server.askedFor('accounts').single.headers['authorization'], 'Bearer short-1');
    expect(server.calls.isSignedIn, isTrue);
  });

  test('only the long key is kept on the phone', () async {
    await server.signIn.checkCode('someone@example.com', '123456');
    expect(server.kept.read('sign-in'), 'long-1');
  });

  test('someone with accounts is back, and is told when Gmail stopped', () async {
    server.answers['accounts'] = (
      200,
      [
        {'id': 'a'},
      ],
    );
    server.answers['status'] = (
      200,
      {
        'connection': {'last_error': null},
      },
    );
    expect((await server.signIn.checkCode('a@example.com', '123456')).hasGmail, isTrue);
    server.answers['status'] = (
      200,
      {
        'connection': {'last_error': 'reconnect'},
      },
    );
    expect((await server.signIn.checkCode('a@example.com', '123456')).hasGmail, isFalse);
    server.answers['status'] = (200, {'connection': null});
    final who = await server.signIn.checkCode('a@example.com', '123456');
    expect((who.isNew, who.hasGmail), (false, false));
  });

  test('a wrong code, too many tries and a dropped connection each say what to do', () async {
    server.answers['verify'] = (403, {'error_code': 'otp_expired'});
    await expectLater(server.signIn.checkCode('a@example.com', '000000'), says('newest email'));
    expect(server.calls.isSignedIn, isFalse);
    server.answers['otp'] = (429, {'error_code': 'over_email_send_rate_limit'});
    await expectLater(server.signIn.sendCode('a@example.com'), says('Wait a few minutes'));
    server.answers.remove('otp');
    final offline = ServerCalls(
      address: 'https://example.supabase.co',
      publicKey: 'public',
      kept: server.kept,
      client: MockClient((_) async => throw http.ClientException('offline')),
    );
    await expectLater(EmailSignIn(offline).sendCode('a@example.com'), says('Check your internet'));
  });

  test('requests at the same moment renew the sign-in once', () async {
    server.kept.write('sign-in', 'long-1');
    await Future.wait([for (var i = 0; i < 5; i++) server.calls.get('/rest/v1/accounts')]);
    expect(server.askedFor('token'), hasLength(1));
    expect(server.askedFor('accounts').map((r) => r.headers['authorization']).toSet(), {'Bearer short-2'});
    expect(server.kept.read('sign-in'), 'long-2');
  });

  test('a sign-in ended somewhere else ends here, but a busy server doesn’t end it', () async {
    server.kept.write('sign-in', 'long-1');
    server.answers['token'] = (503, null);
    await expectLater(server.calls.get('/rest/v1/accounts'), throwsA(isA<ServerProblem>()));
    expect(server.calls.isSignedIn, isTrue);
    server.answers['token'] = (400, {'error_code': 'refresh_token_not_found'});
    await expectLater(server.calls.get('/rest/v1/accounts'), throwsA(isA<SignInEnded>()));
    expect(server.calls.isSignedIn, isFalse);
  });

  test('one refused request renews the sign-in and is sent again', () async {
    await server.signIn.checkCode('a@example.com', '123456');
    server.answers['accounts'] = (401, {'error': 'sign_in'});
    server.onAsked = (request) {
      if (request.url.path.endsWith('token')) server.answers['accounts'] = (200, <Object>[]);
    };
    expect(await server.calls.get('/rest/v1/accounts'), isEmpty);
    expect(server.kept.read('sign-in'), 'long-2');
  });

  test('a request that stays refused fails, but the person stays signed in', () async {
    await server.signIn.checkCode('a@example.com', '123456');
    server.asked.clear();
    server.answers['accounts'] = (401, {'error': 'sign_in'});
    await expectLater(server.calls.get('/rest/v1/accounts'), throwsA(isA<ServerSaidNo>()));
    expect(server.askedFor('accounts'), hasLength(2));
    expect(server.calls.isSignedIn, isTrue);
  });

  test('a sign-in removed from another phone ends at the next request', () async {
    await server.signIn.checkCode('a@example.com', '123456');
    server.answers['accounts'] = (401, {'error': 'sign_in'});
    server.answers['token'] = (400, {'error_code': 'refresh_token_not_found'});
    await expectLater(server.calls.get('/rest/v1/accounts'), throwsA(isA<SignInEnded>()));
    expect(server.calls.isSignedIn, isFalse);
  });

  test('when another tab renewed first, its newer key is used', () async {
    server.kept.write('sign-in', 'long-1');
    server.answers['token'] = (400, {'error_code': 'refresh_token_already_used'});
    server.onAsked = (request) {
      if (!request.url.path.endsWith('token')) return;
      if (request.body.contains('long-1')) {
        server.kept.write('sign-in', 'long-from-the-other-tab');
      } else {
        server.answers['token'] = (200, FakeServer.keys('short-2', 'long-2'));
      }
    };
    await server.calls.get('/rest/v1/accounts');
    expect(server.askedFor('token').last.body, contains('long-from-the-other-tab'));
    expect(server.kept.read('sign-in'), 'long-2');
  });

  test('signing out while the sign-in is being renewed stays signed out', () async {
    server.kept.write('sign-in', 'long-1');
    server.onAsked = (request) {
      if (request.url.path.endsWith('token')) server.kept.remove('sign-in');
    };
    await expectLater(server.calls.get('/rest/v1/accounts'), throwsA(isA<SignInEnded>()));
    expect(server.calls.isSignedIn, isFalse);
  });

  test('signing out forgets the keys, even without internet', () async {
    await server.signIn.checkCode('a@example.com', '123456');
    server.answers['logout'] = (500, null);
    await expectLater(server.signIn.signOut(), throwsA(isA<ServerProblem>()));
    expect(server.calls.isSignedIn, isFalse);
  });

  test('another email for the open account is asked for as that person', () async {
    await server.signIn.checkCode('a@example.com', '123456');
    server.answers['user'] = (422, {'error_code': 'email_exists'});
    await expectLater(server.signIn.sendCode('b@example.com', forThisAccount: true), says('another Sumbeam account'));
    expect(server.askedFor('user').single.headers['authorization'], 'Bearer short-1');
  });
}
