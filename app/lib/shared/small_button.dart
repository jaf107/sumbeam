import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import 'tap_area.dart';

/// A button as wide as its word. It looks 34 high, but a finger can hit 44.
class SmallButton extends StatelessWidget {
  const SmallButton(this.name, {super.key, this.isMain = false, this.icon, this.label, required this.onTap});

  final String name;

  /// What a screen reader says, when the name alone says too little.
  final String? label;
  final bool isMain;
  final AppIcon? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final fill = isMain ? look.main : Fill(look.tint, look.ink);
    return TapArea(
      onTap: onTap,
      label: label ?? name,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
        child: Align(
          widthFactor: 1,
          heightFactor: 1,
          child: Container(
            constraints: const BoxConstraints(minHeight: 34),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: look.box(fill.color),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                if (icon case final icon?) LineIcon(icon, size: 18, color: fill.text, thickness: 2),
                Flexible(child: Words(name, heavy: true, color: fill.text)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
