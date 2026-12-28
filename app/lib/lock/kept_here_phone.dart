import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'kept_on_phone.dart';

/// The iPhone's Keychain, or Android's own locked store. Only this phone can read it, and it is left out of backups.
const _store = FlutterSecureStorage(
  iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
);

/// The Keychain answers slowly, so everything is read once when Sumbeam opens.
Future<KeptOnPhone> keptHere() async => _KeptInKeychain(await _readAll());

/// A read that fails is never taken as "nothing saved", because Sumbeam would then make a new data key over the real one.
Future<Map<String, String>> _readAll() async {
  try {
    return await _store.readAll();
  } catch (_) {
    // Before the first unlock after a restart, iOS keeps the Keychain shut. Wait for the unlock, then read again.
    if (await _store.isCupertinoProtectedDataAvailable() != false) rethrow;
    await _store.onCupertinoProtectedDataAvailabilityChanged!.firstWhere((isOpen) => isOpen);
    return _store.readAll();
  }
}

class _KeptInKeychain implements KeptOnPhone {
  _KeptInKeychain(this._kept);

  final Map<String, String> _kept;

  @override
  String? read(String name) => _kept[name];

  // The screens go on at once. The Keychain takes each change in the order it was made.
  @override
  void write(String name, String value) {
    _kept[name] = value;
    _store.write(key: name, value: value);
  }

  @override
  void remove(String name) {
    _kept.remove(name);
    _store.delete(key: name);
  }
}
