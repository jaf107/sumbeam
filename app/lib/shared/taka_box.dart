import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../look/look.dart';
import '../look/words.dart';
import '../money/taka.dart';
import 'text_box.dart';

/// A small box for whole taka, for a list where several amounts are typed one after the other.
class TakaBox extends StatelessWidget {
  const TakaBox({super.key, required this.controller, required this.label, required this.onChanged});

  final TextEditingController controller;
  final String label;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => TextBox(
    controller: controller,
    label: label,
    hint: '0',
    typing: digitsOnly,
    formats: const [TakaFormat()],
    isRight: true,
    before: Padding(
      padding: const EdgeInsets.only(right: 4),
      child: Text('৳', style: wordsStyle(context, WordSize.body, heavy: true, color: Look.of(context).ink)),
    ),
    onChanged: onChanged,
  );
}

/// The amount in the box in poisha. Null when nothing is typed.
int? typedTaka(TextEditingController controller) {
  final whole = int.tryParse(controller.text.replaceAll(',', ''));
  return whole == null ? null : taka(whole);
}

/// Keeps whole taka, or dollars, and writes them with commas. Bangla digits work too, and poisha after the point are left out.
class TakaFormat extends TextInputFormatter {
  const TakaFormat([this.write = digits]);

  /// Puts the commas in. A dollar box gives [foreignDigits].
  final String Function(int) write;

  static const _bangla = '০১২৩৪৫৬৭৮৯';
  static const _mostDigits = 9;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue typed) {
    final latin = typed.text
        .split('.')
        .first
        .replaceAllMapped(RegExp('[$_bangla]'), (m) => '${_bangla.indexOf(m[0]!)}');
    final only = latin.replaceAll(RegExp(r'\D'), '');
    // One digit too many changes nothing. Cutting it off would leave another amount than the one that was meant.
    if (only.length > _mostDigits) return old;
    final text = only.isEmpty ? '' : write(taka(int.parse(only)));
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
