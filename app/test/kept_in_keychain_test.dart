import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/lock/kept_here.dart';
import 'package:sumbeam/lock/kept_on_phone.dart';
import 'package:sumbeam/recovery/locked_key.dart';

void main() {
  test('the sign-in is still there after Sumbeam closes and opens again', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final first = await keptHere();
    first.write('way', 'email');
    first.write('yes', 'true');
    first.remove('yes');
    await first.saved();

    final again = await keptHere();
    expect(again.read('way'), 'email');
    expect(again.read('yes'), isNull);
  });

  test('a Keychain that can’t be read is never taken as empty, so no new data key replaces the real one', () async {
    final keychain = _ShutKeychain({dataKeyName: 'the real key'});
    FlutterSecureStoragePlatform.instance = keychain;

    await expectLater(keptHere(), throwsA(isA<StateError>()));
    expect(keychain.data, {dataKeyName: 'the real key'});
  });

  test('a data key is stored and read back before Sumbeam trusts it', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final kept = await keptHere();
    final key = dataKeyIn(kept);
    await kept.saved();
    expect((await keptHere()).read(dataKeyName), isNotNull);
    expect(dataKeyIn(await keptHere()), key);
  });

  test('a write the Keychain didn’t take is found before anything is locked with it', () async {
    FlutterSecureStoragePlatform.instance = _ForgetfulKeychain({});
    final kept = await keptHere();
    dataKeyIn(kept);
    await expectLater(kept.saved(), throwsStateError);
  });

  test('a device that had a data key never makes a new one when the key is gone', () {
    for (final mark in ['database-key', 'data-key-in']) {
      final kept = KeptWhileOpen()..write(mark, 'something');
      expect(() => dataKeyIn(kept), throwsStateError);
      expect(kept.read(dataKeyName), isNull);
    }
    // A new device makes its first one.
    expect(dataKeyIn(KeptWhileOpen()), hasLength(32));
  });

  group('right after a restart, before the first unlock', () {
    final keychain = {dataKeyName: 'the real key'};
    late bool open;
    late Completer<void> unlock;
    setUp(() {
      open = false;
      unlock = Completer();
    });
    Future<Map<String, String>> read() async => open ? keychain : throw StateError('locked');
    Future<void> opens() => unlock.future.then((_) => open = true);

    test('Sumbeam waits for the unlock and then reads the real data key', () async {
      var done = false;
      final reading = readWhenOpen(read, isOpen: () async => open, opens: opens)..then((_) => done = true);
      await pumpEventQueue();
      expect(done, isFalse);
      unlock.complete();
      expect(await reading, {dataKeyName: 'the real key'});
    });

    test('a phone that locks again during the read also waits', () async {
      var asked = 0;
      // The first question says "open", but the read finds it shut.
      final reading = readWhenOpen(read, isOpen: () async => asked++ == 0 || open, opens: opens);
      await pumpEventQueue();
      unlock.complete();
      expect(await reading, {dataKeyName: 'the real key'});
    });

    test('"Unlock your iPhone once" shows, and Try again reads only once the phone is open', () async {
      VoidCallback? tryAgain;
      var done = false;
      final reading = readWhenOpen(
        read,
        isOpen: () async => open,
        opens: () => Completer<void>().future, // The phone never says it opened.
        whileShut: (again) => tryAgain = again,
      )..then((_) => done = true);
      await pumpEventQueue();
      expect(tryAgain, isNotNull);
      tryAgain!();
      await pumpEventQueue();
      expect(done, isFalse, reason: 'still shut');
      open = true;
      tryAgain!();
      expect(await reading, {dataKeyName: 'the real key'});
      tryAgain!(); // A late tap does nothing.
    });

    test('an open Keychain shows no page', () async {
      open = true;
      var shown = false;
      await readWhenOpen(read, isOpen: () async => open, opens: opens, whileShut: (_) => shown = true);
      expect(shown, isFalse);
    });
  });
}

/// Like the iPhone's Keychain before the first unlock after a restart.
class _ShutKeychain extends TestFlutterSecureStoragePlatform {
  _ShutKeychain(super.data);

  @override
  Future<Map<String, String>> readAll({required Map<String, String> options}) => throw StateError('locked');
}

/// Says yes to each write, but keeps nothing.
class _ForgetfulKeychain extends TestFlutterSecureStoragePlatform {
  _ForgetfulKeychain(super.data);

  @override
  Future<void> write({required String key, required String value, required Map<String, String> options}) async {}
}
