import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/server/outside_sign_in.dart';
import 'package:sumbeam/settings/settings.dart';

import 'sign_in_test.dart' show FakeServer, says;

void main() {
  late FakeServer server;
  late List<Uri> opened;

  /// In the web app, leaving loads Sumbeam again from the start, so [open] never comes back unless [comesBack].
  /// The iPhone's sign-in window comes back with [windowSays].
  OutsideSignIn signIn({
    Map<String, String> answer = const {},
    bool comesBack = false,
    Map<String, String>? windowSays,
  }) => OutsideSignIn(server.calls, server.kept, answer, (address) async {
    opened.add(address);
    if (windowSays != null) return windowSays;
    if (!comesBack) throw const _Left();
    return const {};
  });

  Future<void> leave(OutsideSignIn from, {bool forThisAccount = false}) =>
      expectLater(from.start(SignIn.google, forThisAccount: forThisAccount), throwsA(isA<_Left>()));

  Map<String, Object?> google({required Duration ago, Duration accountAge = const Duration(days: 30)}) => {
    ...FakeServer.keys('short-1', 'long-1'),
    'user': {
      'created_at': DateTime.now().toUtc().subtract(accountAge).toIso8601String(),
      'identities': [
        {'provider': 'google', 'created_at': DateTime.now().toUtc().subtract(ago).toIso8601String()},
      ],
    },
  };

  setUp(() {
    server = FakeServer();
    opened = [];
    server.answers['settings'] = (
      200,
      {
        'external': {'google': true, 'apple': false, 'email': true, 'facebook': false},
      },
    );
    server.answers['accounts'] = (
      200,
      [
        {'id': 'a'},
      ],
    );
    server.answers['status'] = (200, {'connection': null});
  });

  test('only the ways that are switched on are offered, and email always is', () async {
    expect(await signIn().waysIn(), {SignIn.google, SignIn.email});
    server.answers['settings'] = (503, null);
    expect(await signIn().waysIn(), {SignIn.email});
    expect(await OutsideSignIn(server.calls, server.kept, const {}, null).waysIn(), {SignIn.email});
  });

  test('the server only hears the fingerprint of the secret, and the secret proves the answer is ours', () async {
    await leave(signIn());
    final asked = opened.single;
    expect('$asked', startsWith('https://example.supabase.co/auth/v1/authorize?'));
    final back = signIn(answer: {'code': 'from-google'});
    expect(back.isBackFromSignIn, isTrue);
    server.answers['token'] = (200, google(ago: const Duration(days: 3)));
    final who = (await back.finishSignIn())!;
    expect((who.isNew, who.justConnected), (false, null));
    final sent = jsonDecode(server.askedFor('token').single.body) as Map;
    expect(sent['auth_code'], 'from-google');
    final fingerprint = await Sha256().hash(ascii.encode(sent['code_verifier'] as String));
    expect(asked.queryParameters['code_challenge'], base64Url.encode(fingerprint.bytes).replaceAll('=', ''));
    expect(asked.query, isNot(contains(sent['code_verifier'])));
    expect(server.calls.isSignedIn, isTrue);
    // Used up: the same address opened again does nothing.
    expect(signIn(answer: {'code': 'from-google'}).isBackFromSignIn, isFalse);
  });

  test('a link from a stranger signs nobody in', () async {
    final tricked = signIn(answer: {'code': 'of-a-stranger'});
    expect(tricked.isBack, isFalse);
    expect(await tricked.finishSignIn(), isNull);
    expect(server.asked, isEmpty);
  });

  test('it says so when Google was added to the account just now', () async {
    await leave(signIn());
    server.answers['token'] = (200, google(ago: const Duration(seconds: 5)));
    expect((await signIn(answer: {'code': 'c'}).finishSignIn())!.justConnected, SignIn.google);
    await leave(signIn());
    server.answers['token'] = (200, google(ago: const Duration(seconds: 5), accountAge: const Duration(seconds: 5)));
    expect((await signIn(answer: {'code': 'c'}).finishSignIn())!.justConnected, isNull);
  });

  test('cancelling, or pressing Back, changes nothing', () async {
    await leave(signIn());
    final cancelled = signIn(answer: {'error': 'access_denied'});
    await expectLater(cancelled.finishSignIn(), says('Google didn’t finish'));
    expect(server.calls.isSignedIn, isFalse);
    await signIn(comesBack: true).start(SignIn.google);
    expect(signIn(answer: {'code': 'c'}).isBack, isFalse);
  });

  test('the iPhone signs in without leaving, and comes back to its own address', () async {
    server.answers['token'] = (200, google(ago: const Duration(days: 3)));
    final phone = signIn(windowSays: {'code': 'from-google'});
    await phone.start(SignIn.google);
    expect(opened.single.queryParameters['redirect_to'], 'app.sumbeam://signed-in');
    expect((await phone.finishSignIn())!.isNew, isFalse);
    expect(server.calls.isSignedIn, isTrue);
  });

  test('closing the iPhone’s sign-in window changes nothing', () async {
    final phone = signIn(windowSays: const {});
    await phone.start(SignIn.google);
    expect(phone.isBack, isFalse);
    expect(await phone.finishSignIn(), isNull);
    expect(server.calls.isSignedIn, isFalse);
  });

  group('connecting Google to the open account', () {
    setUp(() async {
      server.calls.startSignIn(FakeServer.keys('short-1', 'long-1'));
      server.answers['authorize'] = (200, {'url': 'https://accounts.google.com/o/oauth2/v2/auth?state=x'});
      server.answers['user'] = (
        200,
        {
          'identities': [
            {'provider': 'google', 'identity_id': 'g-1'},
          ],
        },
      );
    });

    test('it asks as that person, and they stay signed in as they were', () async {
      await leave(signIn(), forThisAccount: true);
      expect(opened.single.host, 'accounts.google.com');
      expect(server.askedFor('authorize').single.headers['authorization'], 'Bearer short-1');
      final back = signIn(answer: {'code': 'c'});
      expect((back.isBack, back.isBackFromSignIn), (true, false));
      expect(await back.finishConnecting(), (way: SignIn.google, problem: null));
      expect(server.askedFor('token'), isEmpty);
      expect(server.kept.read('sign-in'), 'long-1');
      expect(await back.finishConnecting(), isNull);
    });

    test('one that opens another account is not connected', () async {
      await leave(signIn(), forThisAccount: true);
      final back = signIn(answer: {'error': 'server_error', 'error_code': 'identity_already_exists'});
      expect((await back.finishConnecting())!.problem, contains('another Sumbeam account'));
    });

    test('it believes only the server about whether it worked', () async {
      await leave(signIn(), forThisAccount: true);
      server.answers['user'] = (200, {'identities': <Object>[]});
      expect((await signIn(answer: {'code': 'c'}).finishConnecting())!.problem, contains('Nothing has changed'));
    });

    test('a page that isn’t Google’s is never opened', () async {
      server.answers['authorize'] = (200, {'url': 'https://accounts.google.com.example.com/'});
      await expectLater(signIn().start(SignIn.google, forThisAccount: true), says('Check your internet'));
      expect(opened, isEmpty);
    });

    test('when the server doesn’t allow connecting, it says that and not that Google is off', () async {
      server.answers['authorize'] = (404, {'error_code': 'manual_linking_disabled'});
      await expectLater(signIn().start(SignIn.google, forThisAccount: true), says('doesn’t allow connecting Google'));
    });

    test('disconnecting removes only Google, and says why when it can’t', () async {
      server.answers['g-1'] = (200, {});
      await signIn().disconnect(SignIn.google);
      expect(server.askedFor('g-1').single.method, 'DELETE');
      server.answers['g-1'] = (422, {'error_code': 'single_identity_not_deletable'});
      await expectLater(signIn().disconnect(SignIn.google), says('You made this account with Google'));
    });
  });
}

/// Sumbeam is gone from the screen.
class _Left implements Exception {
  const _Left();
}
