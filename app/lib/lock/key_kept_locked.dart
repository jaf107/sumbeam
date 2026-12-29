import 'dart:async';

import '../recovery/locked_key.dart';
import 'kept_on_phone.dart';

/// Where the web keeps the data key, locked with a key that only the browser can use (`kept_here_web.dart`).
const lockedDataKeyName = 'data-key-locked';

/// Keeps the data key in [plain] only locked with [lock], and the plain key only in memory. So a script that reads
/// the browser's storage gets nothing that opens the data. Everything else goes to [plain] as it is.
///
/// A data key that an older Sumbeam kept plain is locked and then removed, the first time this opens. When a locked
/// key opens too, it wins: then the plain one came from an old Sumbeam tab that didn't see it.
class KeyKeptLocked implements KeptOnPhone {
  KeyKeptLocked._(this._plain, this._lock, this._key);

  /// [open] gives back what [lock] locked, or null when it can't, for example because the browser lost its key.
  static Future<KeyKeptLocked> open(
    KeptOnPhone plain, {
    required Future<String> Function(String key) lock,
    required Future<String?> Function(String locked) open,
  }) async {
    final old = plain.read(dataKeyName);
    final locked = plain.read(lockedDataKeyName);
    final opened = locked == null ? null : await open(locked);
    final kept = KeyKeptLocked._(plain, lock, opened ?? old);
    if (old != null) {
      if (opened == null) kept.write(dataKeyName, old);
      await kept.saved();
      plain.remove(dataKeyName);
      await plain.saved();
    }
    return kept;
  }

  final KeptOnPhone _plain;
  final Future<String> Function(String key) _lock;
  String? _key;

  /// Locking takes a moment, so each change waits for the one before. One that failed doesn't stop the next.
  Future<void> _last = Future.value();

  void _then(FutureOr<void> Function() step) => _last = _last.catchError((Object _) {}).then((_) => step());

  // A locked key that can't be opened stays in [_plain], so `dataKeyIn` knows not to make a new one.
  @override
  String? read(String name) => name == dataKeyName ? _key : _plain.read(name);

  @override
  void write(String name, String value) {
    if (name != dataKeyName) return _plain.write(name, value);
    _key = value;
    _then(() async => _plain.write(lockedDataKeyName, await _lock(value)));
  }

  @override
  void remove(String name) {
    if (name != dataKeyName) return _plain.remove(name);
    _key = null;
    _then(() => _plain.remove(lockedDataKeyName));
  }

  @override
  Future<void> saved() => _last.then((_) => _plain.saved());
}
