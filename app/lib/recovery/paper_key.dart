import 'package:cryptography/cryptography.dart';

/// Letters that can't be mistaken for each other when written by hand: no I, L, O or U.
const _letters = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

/// 20 random bytes, written as 32 letters in groups of four, such as "K7QM 2XWD …". Nobody can guess 160 bits.
String newPaperKey() {
  final bytes = SecretKeyData.random(length: 20).bytes;
  final bits = bytes.fold(BigInt.zero, (sum, byte) => (sum << 8) | BigInt.from(byte));
  final letters = [for (var i = 31; i >= 0; i--) _letters[((bits >> (i * 5)) & BigInt.from(31)).toInt()]];
  return [for (var i = 0; i < 32; i += 4) letters.sublist(i, i + 4).join()].join(' ');
}

/// The bytes behind what the person typed, or null when it isn't a whole key. Spaces, dashes and small letters are
/// fine, and O, I and L are read as 0, 1 and 1, as people write them.
List<int>? readPaperKey(String typed) {
  final clean = typed
      .toUpperCase()
      .replaceAll(RegExp(r'[\s-]'), '')
      .replaceAll('O', '0')
      .replaceAll(RegExp('[IL]'), '1');
  if (clean.length != 32 || clean.split('').any((c) => !_letters.contains(c))) return null;
  final bits = clean.split('').fold(BigInt.zero, (sum, c) => (sum << 5) | BigInt.from(_letters.indexOf(c)));
  return [for (var i = 19; i >= 0; i--) ((bits >> (i * 8)) & BigInt.from(255)).toInt()];
}
