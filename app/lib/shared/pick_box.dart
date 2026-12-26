import 'package:flutter/widgets.dart';

import '../look/look.dart';
import '../look/words.dart';
import 'tap_area.dart';

/// A box that shows what is chosen and opens a sheet to change it, such as "Account, Cash".
class PickBox extends StatelessWidget {
  const PickBox({super.key, required this.label, required this.chosen, required this.onTap});

  final String label;
  final String chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return TapArea(
      onTap: onTap,
      label: '$label, $chosen',
      child: Container(
        constraints: const BoxConstraints(minHeight: 58),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: look.box(look.tint),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Words(label, size: WordSize.small, color: look.quietInk),
            Words(chosen, heavy: true),
          ],
        ),
      ),
    );
  }
}

/// Side by side, or below each other when the text is large.
class PickBoxes extends StatelessWidget {
  const PickBoxes(this.boxes, {super.key});

  final List<PickBox> boxes;

  @override
  Widget build(BuildContext context) => hasLargeText(context)
      ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: boxes)
      : Row(spacing: 8, children: [for (final box in boxes) Expanded(child: box)]);
}
