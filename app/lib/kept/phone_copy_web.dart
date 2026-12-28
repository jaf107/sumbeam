import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart';

import '../lock/kept_on_phone.dart';
import 'phone_copy_kind.dart';

PhoneCopy phoneCopy(KeptOnPhone _) => _BrowserCopy();

/// Uses the browser's own small database, and its own locks. The key can be used here but never read, not even by our
/// own code, so someone who copies the browser's files can't simply open them.
class _BrowserCopy implements PhoneCopy {
  static const _box = 'kept';
  static const _keyName = 'key';

  Future<IDBDatabase>? _opening;
  Future<CryptoKey>? _key;

  Future<IDBDatabase> get _database => _opening ??= () {
    final request = window.indexedDB.open('sumbeam', 1);
    request.onupgradeneeded = ((Event _) {
      (request.result! as IDBDatabase).createObjectStore(_box);
    }).toJS;
    return _answer<IDBDatabase>(request);
  }();

  /// Runs one request and waits until the browser has really written it.
  Future<T> _ask<T extends JSAny?>(IDBRequest Function(IDBObjectStore box) ask, {bool writes = false}) async {
    final work = (await _database).transaction(_box.toJS, writes ? 'readwrite' : 'readonly');
    final done = Completer<void>();
    work.oncomplete = ((Event _) => done.complete()).toJS;
    work.onabort = ((Event _) => done.completeError(const _CantKeep())).toJS;
    final answer = _answer<T>(ask(work.objectStore(_box)));
    await Future.wait([answer, done.future]);
    return answer;
  }

  static Future<T> _answer<T extends JSAny?>(IDBRequest request) {
    final answer = Completer<T>();
    request.onsuccess = ((Event _) => answer.complete(request.result as T)).toJS;
    request.onerror = ((Event _) => answer.completeError(const _CantKeep())).toJS;
    return answer.future;
  }

  Future<CryptoKey> _makeOrFindKey() async {
    final kept = await _ask<CryptoKey?>((box) => box.get(_keyName.toJS));
    if (kept != null) return kept;
    final made =
        await window.crypto.subtle
                .generateKey(
                  {'name': 'AES-GCM', 'length': 256}.jsify()! as JSObject,
                  false, // it can't be read
                  ['encrypt'.toJS, 'decrypt'.toJS].toJS,
                )
                .toDart
            as CryptoKey;
    await _ask<JSAny?>((box) => box.put(made, _keyName.toJS), writes: true);
    return made;
  }

  static JSObject _lockWith(Uint8List start) => {'name': 'AES-GCM', 'iv': start.toJS}.jsify()! as JSObject;

  @override
  Future<String?> read(String name) async {
    try {
      final kept = await _ask<JSUint8Array?>((box) => box.get(name.toJS));
      if (kept == null) return null;
      final (start, locked) = (kept.toDart.sublist(0, 12), kept.toDart.sublist(12));
      final key = await (_key ??= _makeOrFindKey());
      final open = await window.crypto.subtle.decrypt(_lockWith(start), key, locked.toJS).toDart;
      return utf8.decode((open! as JSArrayBuffer).toDart.asUint8List());
    } catch (_) {
      // Damaged, or from a key that is gone. The server has everything that was saved.
      return null;
    }
  }

  @override
  Future<bool> write(String name, String text) async {
    try {
      final key = await (_key ??= _makeOrFindKey());
      // A new start each time, because the same one twice would weaken the lock.
      final start = Uint8List(12);
      final random = start.toJS;
      window.crypto.getRandomValues(random);
      final used = random.toDart;
      final locked = await window.crypto.subtle.encrypt(_lockWith(used), key, utf8.encode(text).toJS).toDart;
      final whole = Uint8List.fromList([...used, ...(locked! as JSArrayBuffer).toDart.asUint8List()]);
      await _ask<JSAny?>((box) => box.put(whole.toJS, name.toJS), writes: true);
      return true;
    } catch (_) {
      _key = null;
      return false; // private windows and full phones keep nothing
    }
  }

  @override
  Future<void> forget() async {
    _key = null;
    try {
      await _ask<JSAny?>((box) => box.clear(), writes: true);
    } catch (_) {
      // Then there was nothing kept either.
    }
  }
}

class _CantKeep implements Exception {
  const _CantKeep();
}
