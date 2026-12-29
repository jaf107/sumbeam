import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';

import '../money/make_id.dart';

/// Handing the data key to a new device (P16, G14). The new device shows a QR code with a one-time public key. A device
/// already in locks the data key with it and leaves it on our server, which can't open it. Only the new device, which
/// never lets its private key out, can.

final _x25519 = X25519();
final _aes = AesGcm.with256bits();
final _hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);

/// The new device's side: the QR code's link, and opening what comes back.
class NewDevice {
  NewDevice._(this.id, this._pair, this._publicKey);

  static Future<NewDevice> start() async {
    final pair = await _x25519.newKeyPair();
    return NewDevice._(makeId(), pair, (await pair.extractPublicKey()).bytes);
  }

  /// The row of `device_handoffs` the key arrives in.
  final String id;
  final SimpleKeyPair _pair;
  final List<int> _publicKey;

  /// What the QR code holds. A phone's camera opens it in Sumbeam. All of it is after `#`, so it never reaches a server.
  String link(Uri app, String kind) =>
      '${app.isScheme('http') || app.isScheme('https') ? app.origin : 'https://sumbeam.app'}/#add=${_asked(kind)}';

  /// What this device shows under the QR code, for the person to compare with the other device.
  String code(String kind) => compareCode(_asked(kind));

  String _asked(String kind) => '$id.${base64UrlEncode(_publicKey)}.$kind';

  /// The data key in [box], or null when it isn't for this device.
  Future<List<int>?> open(String box) async {
    try {
      final bytes = base64Decode(box);
      final theirs = SimplePublicKey(bytes.sublist(0, 32), type: KeyPairType.x25519);
      final lock = await _lockFor(await _x25519.sharedSecretKey(keyPair: _pair, remotePublicKey: theirs), id);
      return await _aes.decrypt(
        SecretBox.fromConcatenation(bytes.sublist(32), nonceLength: 12, macLength: 16),
        secretKey: lock,
      );
    } on Object {
      return null;
    }
  }
}

/// What a QR code's link asks for, or null when it isn't a link to add a device. [code] is what the new device shows.
typedef AddRequest = ({String id, List<int> publicKey, String kind, String code});

AddRequest? readAddLink(String fragment) {
  // 32 bytes are 43 letters and one "=". Exactly that, so one key has one link and one code, and nothing throws.
  final parts = RegExp(r'^add=(([0-9a-f-]{36})\.([A-Za-z0-9_-]{43}=)\.(\w+))$').firstMatch(fragment);
  if (parts == null) return null;
  final publicKey = base64Url.decode(parts[3]!);
  return (id: parts[2]!, publicKey: publicKey, kind: parts[4]!, code: compareCode(parts[1]!));
}

/// Six digits from the whole link, such as "482 913". Anyone can send a link, so the person checks that the new device
/// in front of them shows the same digits before the data key goes. The space never breaks.
String compareCode(String asked) {
  final hash = const DartSha256().hashSync(utf8.encode(asked)).bytes;
  final number = hash.take(4).fold(0, (sum, byte) => sum * 256 + byte) % 1000000;
  final digits = '$number'.padLeft(6, '0');
  return '${digits.substring(0, 3)}\u00A0${digits.substring(3)}';
}

/// The old device's side: [dataKey], locked so that only the device that showed [request] can open it.
Future<String> lockForNewDevice(List<int> dataKey, AddRequest request) async {
  final mine = await _x25519.newKeyPair();
  final theirs = SimplePublicKey(request.publicKey, type: KeyPairType.x25519);
  final lock = await _lockFor(await _x25519.sharedSecretKey(keyPair: mine, remotePublicKey: theirs), request.id);
  final box = await _aes.encrypt(dataKey, secretKey: lock);
  return base64Encode([...(await mine.extractPublicKey()).bytes, ...box.concatenation()]);
}

/// The shared secret, made into a key for this one handover.
Future<SecretKey> _lockFor(SecretKey shared, String id) =>
    _hkdf.deriveKey(secretKey: shared, nonce: utf8.encode(id), info: utf8.encode('sumbeam new device'));
