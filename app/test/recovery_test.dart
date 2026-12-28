import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/recovery/locked_key.dart';
import 'package:sumbeam/recovery/paper_key.dart';

void main() {
  final dataKey = newDataKey();

  /// What a new device does: it has only the copy from the server and what the person gives it.
  Future<List<int>?> onNewDevice(LockedKey locked, List<int> secret) =>
      openKey(LockedKey.fromJson(jsonDecode(jsonEncode(locked.toJson())) as Map<String, Object?>), secret, rounds: 10);

  test('each way back opens the key on a new device, and nothing else does', () async {
    final prf = List.generate(32, (i) => i);
    final paper = readPaperKey(newPaperKey())!;
    final passcode = utf8.encode('river 42 tea');
    for (final (way, secret) in [(WayBack.passkey, prf), (WayBack.paper, paper), (WayBack.passcode, passcode)]) {
      final locked = await lockKey(dataKey, way, secret, passkeyId: 'made-up id', rounds: 10);
      expect(locked.box, isNot(containsAllInOrder(dataKey)), reason: '$way');
      expect(await onNewDevice(locked, secret), dataKey, reason: '$way');
      expect(await onNewDevice(locked, [...secret.skip(1), 0]), isNull, reason: '$way');
    }
  });

  test('the same passcode locks differently each time', () async {
    final passcode = utf8.encode('river 42 tea');
    final first = await lockKey(dataKey, WayBack.passcode, passcode, rounds: 10);
    final second = await lockKey(dataKey, WayBack.passcode, passcode, rounds: 10);
    expect(first.box, isNot(second.box));
  });

  test('a recovery key reads back as written, also typed carelessly', () {
    final key = newPaperKey();
    expect(key, matches(RegExp(r'^([0-9A-HJKMNP-TV-Z]{4} ){7}[0-9A-HJKMNP-TV-Z]{4}$')));
    final bytes = readPaperKey(key)!;
    expect(bytes, hasLength(20));
    expect(readPaperKey(key.toLowerCase().replaceAll(' ', '-')), bytes);
    expect(readPaperKey('O${key.substring(1)}'), readPaperKey('0${key.substring(1)}'));
    expect(readPaperKey(key.substring(5)), isNull);
    expect(readPaperKey('${key.substring(1)}U'), isNull);
  });
}
