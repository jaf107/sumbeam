import 'dart:convert';

import 'package:cryptography/cryptography.dart';

import '../lock/kept_on_phone.dart';

/// How the person can open their data when every device is lost (P17, P18).
enum WayBack { passkey, passcode, paper }

/// The person's data key, locked with one way back. Only this goes to our server, and our server can't open it.
///
/// The way back never locks the data itself. It locks this one key, and the key locks the data (G15). So a new way
/// back means locking one small key again, not all the data.
class LockedKey {
  const LockedKey({required this.way, required this.salt, required this.box, this.passkeyId, this.memory});

  factory LockedKey.fromJson(Map<String, Object?> json) => LockedKey(
    way: WayBack.values.byName(json['way']! as String),
    salt: base64Decode(json['salt']! as String),
    box: base64Decode(json['box']! as String),
    passkeyId: json['passkey'] as String?,
    memory: switch (json['argon2id']) {
      final int memory => memory,
      null => null,
      _ => -1, // not a number: opens nothing
    },
  );

  final WayBack way;

  /// Random, and not secret. It makes the same passcode give a different lock for every person.
  final List<int> salt;

  /// The start, the locked key and its seal, in one piece.
  final List<int> box;

  /// Which passkey to ask for on a new device.
  final String? passkeyId;

  /// For a passcode: the kilobytes Argon2id used. Null on a passcode locked before 29 December 2026, which used PBKDF2.
  final int? memory;

  Map<String, Object?> toJson() => {
    'way': way.name,
    'salt': base64Encode(salt),
    'box': base64Encode(box),
    'passkey': ?passkeyId,
    'argon2id': ?memory,
  };
}

/// A stolen copy can be tried offline, so each guess has to cost time and memory. 64 MB and 3 passes (RFC 9106) take
/// about 2 seconds on the web, once, when a passcode locks or opens the key.
const passcodeMemory = 65536;
const _passes = 3;

/// What passcodes locked before Argon2id used. Only to open those.
const passcodeRounds = 600000;

final _aes = AesGcm.with256bits();

/// Locks [dataKey] with [secret]: the passkey's PRF value, the recovery key, or the passcode's letters.
Future<LockedKey> lockKey(
  List<int> dataKey,
  WayBack way,
  List<int> secret, {
  String? passkeyId,
  int memory = passcodeMemory,
}) async {
  final salt = SecretKeyData.random(length: 16).bytes;
  final argon2 = way == WayBack.passcode ? memory : null;
  final box = await _aes.encrypt(dataKey, secretKey: await _lockFrom(way, secret, salt, argon2, 0));
  return LockedKey(way: way, salt: salt, box: box.concatenation(), passkeyId: passkeyId, memory: argon2);
}

/// The data key, or null when [secret] is wrong. [rounds] is only for a passcode locked before Argon2id.
Future<List<int>?> openKey(LockedKey locked, List<int> secret, {int rounds = passcodeRounds}) async {
  // The copy comes from our server. Argon2id refuses less than 8, a huge number would stop the device, and Sumbeam
  // never makes either.
  if (locked.memory case final memory? when memory < 8 || memory > passcodeMemory) return null;
  final lock = await _lockFrom(locked.way, secret, locked.salt, locked.memory, rounds);
  try {
    final box = SecretBox.fromConcatenation(locked.box, nonceLength: 12, macLength: 16);
    return await _aes.decrypt(box, secretKey: lock);
  } on SecretBoxAuthenticationError {
    return null;
  }
}

Future<SecretKey> _lockFrom(WayBack way, List<int> secret, List<int> salt, int? memory, int rounds) {
  // A passcode is short and made by a person, so it is stretched slowly. The other two are long and random already.
  if (way == WayBack.passcode && memory != null) {
    return Argon2id(
      parallelism: 1,
      memory: memory,
      iterations: _passes,
      hashLength: 32,
    ).deriveKey(secretKey: SecretKey(secret), nonce: salt);
  }
  if (way == WayBack.passcode) {
    return Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: rounds,
      bits: 256,
    ).deriveKey(secretKey: SecretKey(secret), nonce: salt);
  }
  return Hkdf(
    hmac: Hmac.sha256(),
    outputLength: 32,
  ).deriveKey(secretKey: SecretKey(secret), nonce: salt, info: utf8.encode('sumbeam ${way.name}'));
}

/// A new key for the person's data, made on their first device (G13).
List<int> newDataKey() => SecretKeyData.random(length: 32).bytes;

/// Where [dataKeyIn] keeps the data key.
const dataKeyName = 'data-key';

/// Kept once our server has the locked data key.
const wayBackSentName = 'way-back-sent';

/// What only a device that had a data key keeps: the phone database's key (`kept/phone_copy_phone.dart`), the mark
/// that the key is the person's (`server/real_server.dart`), and the web's locked data key (`lock/key_kept_locked.dart`).
const _hadDataKey = ['database-key', 'data-key-in', 'data-key-locked'];

/// The person's data key, made the first time it is needed (G13).
// The phone apps keep it in the iPhone's Keychain or Android's Keystore. The web keeps it in the browser's storage,
// locked with a key that can't be read out (`lock/key_kept_locked.dart`). Sync locks every change with it.
List<int> dataKeyIn(KeptOnPhone kept) {
  final found = kept.read(dataKeyName);
  if (found != null) return base64Decode(found);
  // The key was here, so the store lost it or hides it. A new one would lock the person out of their own data.
  if (_hadDataKey.any((name) => kept.read(name) != null)) throw StateError('The data key is missing');
  final made = newDataKey();
  kept.write(dataKeyName, base64Encode(made));
  return made;
}
