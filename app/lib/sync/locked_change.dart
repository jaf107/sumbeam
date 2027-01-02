import 'dart:convert';

import 'package:cryptography/cryptography.dart';

import '../loading/rows.dart';

final _aes = AesGcm.with256bits();

/// Locks one change with the person's data key. Only their devices can open it. Our server keeps only this.
Future<String> lockChange(Row change, List<int> dataKey) async =>
    base64Encode((await _aes.encrypt(utf8.encode(jsonEncode(change)), secretKey: SecretKey(dataKey))).concatenation());

/// The change, or null when [dataKey] can't open it or it isn't a change at all.
Future<Row?> openChange(String box, List<int> dataKey) async {
  try {
    final locked = SecretBox.fromConcatenation(base64Decode(box), nonceLength: 12, macLength: 16);
    return jsonDecode(utf8.decode(await _aes.decrypt(locked, secretKey: SecretKey(dataKey)))) as Row;
  } on Object {
    return null;
  }
}

/// Which data key locked a row, kept beside it on our server. Nothing can be opened with it. The server refuses to
/// replace the person's locked key with one of another data key, and a device skips changes of another data key.
Future<String> keyCheck(List<int> dataKey) => _madeFrom(dataKey, 'sumbeam key check');

/// Shows our server that this device has the data key, so that it may delete the locked copy (P11). It is sent only
/// then. Nothing can be opened with it.
Future<String> deleteProof(List<int> dataKey) => _madeFrom(dataKey, 'sumbeam delete locked copy');

/// What our server keeps to check [deleteProof] with. The proof can't be made from it.
Future<String> deleteCheck(List<int> dataKey) async => [
  for (final byte in (await Sha256().hash(utf8.encode(await deleteProof(dataKey)))).bytes)
    byte.toRadixString(16).padLeft(2, '0'),
].join();

Future<String> _madeFrom(List<int> dataKey, String what) async => base64Encode(
  await (await Hkdf(
    hmac: Hmac.sha256(),
    outputLength: 32,
  ).deriveKey(secretKey: SecretKey(dataKey), nonce: const [], info: utf8.encode(what))).extractBytes(),
);
