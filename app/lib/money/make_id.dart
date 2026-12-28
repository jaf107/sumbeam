import 'dart:convert';
import 'dart:math';

import 'package:cryptography/dart.dart';

final _random = Random.secure();

/// An id that no other phone will ever make, in the form the database wants (a "version 4 UUID").
/// Because the phone picks it, sending the same new row twice never makes two.
String makeId() => _idOf([for (var i = 0; i < 16; i++) _random.nextInt(256)], 0x40);

/// The same id for the same [parts] on every device, so two devices that read one message give it one id ("version 8").
String idFrom(List<Object?> parts) => _idOf(const DartSha256().hashSync(utf8.encode(jsonEncode(parts))).bytes, 0x80);

String _idOf(List<int> random, int version) {
  final bytes = random.sublist(0, 16);
  bytes[6] = bytes[6] & 0x0f | version;
  bytes[8] = bytes[8] & 0x3f | 0x80;
  final hex = [for (final byte in bytes) byte.toRadixString(16).padLeft(2, '0')].join();
  return [
    hex.substring(0, 8),
    hex.substring(8, 12),
    hex.substring(12, 16),
    hex.substring(16, 20),
    hex.substring(20),
  ].join('-');
}
