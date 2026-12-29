import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sumbeam/kept/move_step.dart';
import 'package:sumbeam/kept/phone_copy_kind.dart';
import 'package:sumbeam/local/device_calls.dart';
import 'package:sumbeam/lock/kept_on_phone.dart';
import 'package:sumbeam/server/real_server.dart';
import 'package:sumbeam/server/server_calls.dart';

/// Everything here is invented.
const _person = '00000000-0000-4000-8000-000000000001';

void main() {
  final client = MockClient((request) async {
    final body = switch (request.url.path) {
      '/auth/v1/user' => {'id': _person},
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

  RealServer server({required bool onDevice}) {
    final kept = KeptWhileOpen()..write('sign-in', 'long');
    final copy = CopyWhileOpen();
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
}
