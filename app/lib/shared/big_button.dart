import 'package:flutter/widgets.dart';

import '../look/look.dart';
import '../look/words.dart';
import 'tap_area.dart';

/// A button as wide as its place. The main one stands out, and a screen has at most one of those.
class BigButton extends StatelessWidget {
  const BigButton(this.name, {super.key, this.isMain = true, required this.onTap});

  final String name;
  final bool isMain;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final fill = isMain ? look.main : Fill(look.tint, look.ink);
    return TapArea(
      onTap: onTap,
      label: name,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        alignment: Alignment.center,
        decoration: look.box(fill.color),
        child: Words(name, heavy: true, color: fill.text),
      ),
    );
  }
}
