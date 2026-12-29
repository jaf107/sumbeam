import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/recovery/locked_key.dart';
import 'package:sumbeam/recovery/paper_key.dart';

import 'support.dart';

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
      final locked = await lockKey(dataKey, way, secret, passkeyId: 'made-up id', memory: 8);
      expect(locked.box, isNot(containsAllInOrder(dataKey)), reason: '$way');
      expect(await onNewDevice(locked, secret), dataKey, reason: '$way');
      expect(await onNewDevice(locked, [...secret.skip(1), 0]), isNull, reason: '$way');
    }
  });

  test('the same passcode locks differently each time', () async {
    final passcode = utf8.encode('river 42 tea');
    final first = await lockKey(dataKey, WayBack.passcode, passcode, memory: 8);
    final second = await lockKey(dataKey, WayBack.passcode, passcode, memory: 8);
    expect(first.box, isNot(second.box));
  });

  test('a passcode is stretched with Argon2id, and the copy says so', () async {
    final locked = await lockKey(dataKey, WayBack.passcode, utf8.encode('river 42 tea'), memory: 8);
    expect(locked.toJson()['argon2id'], 8);
    expect((await lockKey(dataKey, WayBack.paper, readPaperKey(newPaperKey())!)).toJson(), isNot(contains('argon2id')));
  });

  test('a passcode locked before Argon2id still opens', () async {
    // Made by the PBKDF2 code of December 2026 with 10 rounds, from the bytes 0 to 31.
    final old = LockedKey.fromJson({
      'way': 'passcode',
      'salt': 'YM7A7GUjui75isGHNEJxGw==',
      'box': 'YQAp6hUagoj5Clc3gzPsgISi0Yzkv56hF0lZ4YdBsg9ajXFEzplXV1iMELYBBG1hyrjnH3WvTIIyd04s',
    });
    expect(await openKey(old, utf8.encode('an old passcode'), rounds: 10), List.generate(32, (i) => i));
    expect(await openKey(old, utf8.encode('another passcode'), rounds: 10), isNull);
  });

  test('a copy with a wrong memory opens nothing, and nothing breaks', () async {
    final locked = await lockKey(dataKey, WayBack.passcode, utf8.encode('river 42 tea'), memory: 8);
    for (final memory in [1 << 30, 0, -1, '8', 8.5]) {
      final wrong = LockedKey.fromJson({...locked.toJson(), 'argon2id': memory});
      expect(await openKey(wrong, utf8.encode('river 42 tea')), isNull, reason: '$memory');
    }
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

  testWidgets('a passcode shorter than 8 is refused, and a long one locks the key', (tester) async {
    LockedKey? locked;
    await openApp(tester);
    await openWayBack(tester, onLocked: (key) async => locked = key);
    await tap(tester, RegExp('^Passcode,'));
    await tap(tester, 'Choose a passcode');
    for (final (box, typed) in [(0, 'tea 42'), (1, 'tea 42')]) {
      await tester.enterText(find.byType(EditableText).at(box), typed);
    }
    await tap(tester, 'Lock with this passcode');
    expect(find.text('Use at least 8 letters or digits'), findsOneWidget);
    expect(locked, isNull);
    for (final box in [0, 1]) {
      await tester.enterText(find.byType(EditableText).at(box), 'river 42 tea');
    }
    await tester.tap(find.text('Lock with this passcode'));
    await tester.pump();
    expect(find.text('Locking with this passcode…'), findsOneWidget);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    expect(locked?.memory, 8);
  });
}
