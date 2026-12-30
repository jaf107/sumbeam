import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sumbeam/kept/move_step.dart';
import 'package:sumbeam/kept/phone_copy_kind.dart';
import 'package:sumbeam/local/device_calls.dart';
import 'package:sumbeam/lock/kept_on_phone.dart';
import 'package:sumbeam/money/money_store.dart';
import 'package:sumbeam/money/my_money.dart';
import 'package:sumbeam/server/real_server.dart';
import 'package:sumbeam/server/server_calls.dart';
import 'package:sumbeam/server/who_signed_in.dart';

/// Everything here is invented.
const _person = '00000000-0000-4000-8000-000000000001';

void main() {
  // What our server keeps for the person, until the move.
  var serverAccounts = <Object>[];
  setUp(
    () => serverAccounts = [
      {'id': '00000000-0000-4000-8000-0000000000a2'},
    ],
  );

  final client = MockClient((request) async {
    final body = switch (request.url.path) {
      '/auth/v1/user' => {'id': _person},
      '/rest/v1/accounts' => serverAccounts,
      '/rest/v1/locked_keys' => <Object>[],
      '/functions/v1/gmail/download' => {
        'tables': {
          'accounts': [
            {'id': '00000000-0000-4000-8000-0000000000a2', 'user_id': _person, 'name': 'Bank A', 'type': 'bank'},
          ],
        },
        'unreadable': 0,
      },
      _ => null,
    };
    return http.Response(jsonEncode(body ?? {'error': 'not_found'}), body == null ? 404 : 200);
  });

  RealServer server({required bool onDevice, CopyWhileOpen? copy}) {
    final kept = KeptWhileOpen()..write('sign-in', 'long');
    copy ??= CopyWhileOpen();
    final (address, key) = ('https://example.supabase.co', 'public');
    final calls = onDevice
        ? DeviceCalls(address: address, publicKey: key, kept: kept, copy: copy, client: client)
        : ServerCalls(address: address, publicKey: key, kept: kept, client: client);
    calls.startSignIn({'access_token': 'short', 'refresh_token': 'long', 'expires_in': 3600});
    return RealServer(calls, copy: copy, kept: kept, fromOutside: const {});
  }

  test('the move can start only on a device that keeps everything, and only until it has the data', () async {
    final phone = server(onDevice: true);
    final parts = <MovePart>[];
    expect(await phone.canMoveHere(), isTrue);
    expect(await phone.moveHere(onPart: parts.add), (entries: 0, accounts: 1));
    expect(parts, [MovePart.downloading, MovePart.locking, MovePart.checking]);
    expect(await phone.canMoveHere(), isFalse);
  });

  test('after Cancel nothing is kept, also when the copy was locked already', () async {
    for (final cancelAt in [MovePart.downloading, MovePart.locking]) {
      final phone = server(onDevice: true);
      final parts = <MovePart>[];
      expect(await phone.moveHere(onPart: parts.add, isCancelled: () => parts.contains(cancelAt)), isNull);
      expect(await phone.canMoveHere(), isTrue, reason: 'cancelled at $cancelAt');
    }
  });

  test('a build that reads from our server never moves', () async {
    expect(await server(onDevice: false).canMoveHere(), isFalse);
  });

  test('on the move day, the device build never shows or sends what the server build kept', () async {
    final copy = CopyWhileOpen();
    // Not even readable: the device build must not look at it.
    await copy.write('money', 'the server build');
    await copy.write('waiting', 'the server build');
    final phone = server(onDevice: true, copy: copy)
      ..follow(MoneyStore(MyMoney.forNewPerson(DateTime.utc(2026))), onSignInEnded: (_) {});
    expect((await phone.open()).entries, isEmpty);
    expect(await copy.read('money'), 'the server build', reason: 'the way back opens it again');
    expect(await copy.read('waiting'), 'the server build');
  });

  test('a device waiting for the move makes no Cash of its own, so the move can start', () async {
    final phone = server(onDevice: true)
      ..follow(MoneyStore(MyMoney.forNewPerson(DateTime.utc(2026))), onSignInEnded: (_) {});
    expect((await phone.loadMoney()).accounts, isEmpty);
    expect(await phone.canMoveHere(), isTrue);
  });

  test('a device of someone with nothing on our server starts with Cash', () async {
    serverAccounts = [];
    final phone = server(onDevice: true)
      ..follow(MoneyStore(MyMoney.forNewPerson(DateTime.utc(2026))), onSignInEnded: (_) {});
    expect([for (final account in (await phone.loadMoney()).accounts) account.name], ['Cash']);
  });

  test('a device whose data waits for the move or for sync opens Home, not the setup', () async {
    final calls = DeviceCalls(
      address: 'https://example.supabase.co',
      publicKey: 'public',
      kept: KeptWhileOpen()..write('sign-in', 'long'),
      copy: CopyWhileOpen(),
      client: client,
    )..startSignIn({'access_token': 'short', 'refresh_token': 'long', 'expires_in': 3600});
    expect((await whoSignedIn(calls)).isNew, isFalse);
    serverAccounts = [];
    expect((await whoSignedIn(calls)).isNew, isTrue);
  });
}
