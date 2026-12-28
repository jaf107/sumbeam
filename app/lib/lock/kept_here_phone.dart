import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'kept_on_phone.dart';

/// The iPhone's Keychain, or Android's own locked store. Only this phone can read it, and it is left out of backups.
const _store = FlutterSecureStorage(
  iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
);

/// The Keychain answers slowly, so everything is read once when Sumbeam opens. If it can't be read, the person signs in
/// again rather than Sumbeam not opening at all.
Future<KeptOnPhone> keptHere() async => _KeptInKeychain(await _store.readAll().catchError((_) => <String, String>{}));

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
