import 'package:flutter/widgets.dart';

import '../look/look.dart';
import '../look/words.dart';
import 'tap_area.dart';

/// One of a few choices below each other, with a line that explains it. The chosen one has a ring.
class PickOne extends StatelessWidget {
  const PickOne({super.key, required this.name, required this.detail, required this.isChosen, required this.onTap});

  final String name;
  final String detail;
  final bool isChosen;

  /// Null while it can't be changed.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final box = Container(
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: look.box(look.tint),
      // Drawn on top, so the words don't move when it is chosen.
      foregroundDecoration: isChosen
          ? BoxDecoration(
              border: Border.all(color: look.ink, width: 2.5),
              borderRadius: look.box(look.tint).borderRadius,
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Words(name, heavy: true),
          Words(detail, size: WordSize.small, color: look.quietInk),
        ],
      ),
    );
    final label = '$name, $detail';
    return onTap == null
        ? Semantics(container: true, label: label, selected: isChosen, excludeSemantics: true, child: box)
        : TapArea(onTap: onTap!, label: label, isChosen: isChosen, child: box);
  }
}
