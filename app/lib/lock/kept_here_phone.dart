import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'kept_on_phone.dart';

/// The iPhone's Keychain, or Android's own locked store. Only this phone can read it, and it is left out of backups.
const _store = FlutterSecureStorage(
  iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
  // The Mac's own Keychain for apps (the one the iPhone has), so it needs the keychain-access-groups entitlement.
  mOptions: MacOsOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
  // By default Android wipes the whole store when it can't read it, and the data key with it.
  aOptions: AndroidOptions(resetOnError: false),
);

/// The Keychain answers slowly, so everything is read once when Sumbeam opens. [whileShut] shows "Unlock your iPhone
/// once" (`unlock_once_page.dart`) while the Keychain is shut.
Future<KeptOnPhone> keptHere({void Function(VoidCallback tryAgain)? whileShut}) async => _KeptInKeychain({
  ...await readWhenOpen(
    _store.readAll,
    isOpen: _store.isCupertinoProtectedDataAvailable,
    opens: () => _store.onCupertinoProtectedDataAvailabilityChanged!.firstWhere((isOpen) => isOpen),
    whileShut: whileShut,
  ),
});

/// Before the first unlock after a restart, iOS keeps the Keychain shut. Sumbeam waits for the unlock, then reads.
/// A read that fails is never taken as "nothing saved", because Sumbeam would then make a new data key over the real one.
@visibleForTesting
Future<Map<String, String>> readWhenOpen(
  Future<Map<String, String>> Function() read, {
  required Future<bool?> Function() isOpen,
  required Future<void> Function() opens,
  void Function(VoidCallback tryAgain)? whileShut,
}) async {
  // Try again asks the phone at once, in case it missed telling Sumbeam about the unlock.
  Future<void> waitForUnlock() async {
    final tries = StreamController<void>();
    whileShut?.call(() {
      if (!tries.isClosed) tries.add(null);
    });
    try {
      await Future.any([opens(), tries.stream.asyncMap((_) => isOpen()).firstWhere((open) => open != false)]);
    } finally {
      unawaited(tries.close());
    }
  }

  if (await isOpen() == false) await waitForUnlock();
  try {
    return await read();
  } catch (_) {
    // Android, or the phone locked again just now.
    if (await isOpen() != false) rethrow;
    await waitForUnlock();
    return read();
  }
}

class _KeptInKeychain implements KeptOnPhone {
  _KeptInKeychain(this._kept);

  final Map<String, String> _kept;

  @override
  String? read(String name) => _kept[name];

  /// Each change, in the order it was made. The screens go on at once.
  Future<void> _last = Future.value();
  var _checked = true;

  @override
  void write(String name, String value) {
    _kept[name] = value;
    _then(() => _store.write(key: name, value: value));
  }

  @override
  void remove(String name) {
    _kept.remove(name);
    _then(() => _store.delete(key: name));
  }

  // One that fails doesn't stop the next. `saved` finds it when it reads back.
  void _then(Future<void> Function() change) {
    _checked = false;
    _last = _last.catchError((_) {}).then((_) => change());
  }

  /// Also reads each value back, because a write the Keychain didn't take must not be trusted with a key.
  @override
  Future<void> saved() async {
    if (_checked) return;
    final last = _last;
    await last;
    final stored = await _store.readAll();
    for (final MapEntry(:key, :value) in _kept.entries) {
      if (stored[key] != value) throw StateError('The Keychain did not keep $key');
    }
    _checked = identical(last, _last);
  }
}
