import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:web/web.dart';

import 'key_kept_locked.dart';
import 'kept_on_phone.dart';

/// A browser never keeps it shut, so [whileShut] is never called. The data key is kept locked (`key_kept_locked.dart`).
Future<KeptOnPhone> keptHere({void Function(VoidCallback tryAgain)? whileShut}) async {
  final key = await _browserKey();
  final subtle = window.crypto.subtle;
  return KeyKeptLocked.open(
    _KeptInBrowser(),
    lock: (plain) async {
      final start = Uint8List(12);
      window.crypto.getRandomValues(start.toJS);
      final box = await subtle.encrypt(_aes(start), key, utf8.encode(plain).toJS).toDart;
      return base64Encode([...start, ...(box! as JSArrayBuffer).toDart.asUint8List()]);
    },
    open: (locked) async {
      try {
        final bytes = base64Decode(locked);
        final start = bytes.sublist(0, 12);
        final plain = await subtle.decrypt(_aes(start), key, bytes.sublist(12).toJS).toDart;
        return utf8.decode((plain! as JSArrayBuffer).toDart.asUint8List());
      } catch (_) {
        return null;
      }
    },
  );
}

JSObject _aes(Uint8List start) => {'name': 'AES-GCM', 'iv': start.toJS}.jsify()! as JSObject;

/// An AES key that the browser made and keeps in IndexedDB. Nobody can read it out, not even Sumbeam's own code: a
/// script can only use it while it runs on the page. Its own database, so signing out (which empties the offline copy's
/// `sumbeam` database, `kept/phone_copy_web.dart`) never loses it.
Future<CryptoKey> _browserKey() async {
  final opening = window.indexedDB.open('sumbeam-data-key', 1);
  opening.onupgradeneeded = ((Event _) => (opening.result! as IDBDatabase).createObjectStore('keys')).toJS;
  final db = (await _done(opening))! as IDBDatabase;
  IDBObjectStore keys() => db.transaction('keys'.toJS, 'readwrite').objectStore('keys');
  final found = await _done(keys().get('data-key-lock'.toJS));
  if (found != null) return found as CryptoKey;
  final made = await window.crypto.subtle
      .generateKey(
        {'name': 'AES-GCM', 'length': 256}.jsify()! as JSObject,
        false,
        ['encrypt'.toJS, 'decrypt'.toJS].toJS,
      )
      .toDart;
  try {
    await _done(keys().add(made, 'data-key-lock'.toJS));
    return made! as CryptoKey;
  } catch (_) {
    // Another tab made one at the same moment. Both use the one that was stored.
    return (await _done(keys().get('data-key-lock'.toJS)))! as CryptoKey;
  }
}

Future<JSAny?> _done(IDBRequest request) {
  final done = Completer<JSAny?>();
  request.onsuccess = ((Event _) => done.complete(request.result)).toJS;
  request.onerror = ((Event event) {
    event.preventDefault();
    done.completeError(StateError('IndexedDB: ${request.error?.message}'));
  }).toJS;
  return done.future;
}

/// Only pages from Sumbeam's own address can read this, and `web/_headers` lets no other site's code run there.
class _KeptInBrowser implements KeptOnPhone {
  static const _start = 'sumbeam.';

  @override
  String? read(String name) => window.localStorage.getItem('$_start$name');

  @override
  void write(String name, String value) => window.localStorage.setItem('$_start$name', value);

  @override
  void remove(String name) => window.localStorage.removeItem('$_start$name');

  // The browser stores each change before it returns.
  @override
  Future<void> saved() async {}
}
