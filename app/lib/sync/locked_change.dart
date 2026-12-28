import 'dart:convert';

import 'package:cryptography/cryptography.dart';

import '../loading/rows.dart';

final _aes = AesGcm.with256bits();

/// Locks one change with the person's data key. Only their devices can open it. Our server keeps only this.
Future<String> lockChange(Row change, List<int> dataKey) async =>
    base64Encode((await _aes.encrypt(utf8.encode(jsonEncode(change)), secretKey: SecretKey(dataKey))).concatenation());

/// The change, or null when [dataKey] can't open it.
Future<Row?> openChange(String box, List<int> dataKey) async {
  try {
    final locked = SecretBox.fromConcatenation(base64Decode(box), nonceLength: 12, macLength: 16);
    return jsonDecode(utf8.decode(await _aes.decrypt(locked, secretKey: SecretKey(dataKey)))) as Row;
  } on SecretBoxAuthenticationError {
    return null;
  }
}
