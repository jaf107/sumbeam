import 'package:flutter/widgets.dart';

import '../look/look.dart';

/// How much of something is done.
class ProgressBar extends StatelessWidget {
  const ProgressBar(this.share, {super.key});

  /// From 0 to 1.
  final double share;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Container(
      height: 12,
      margin: const EdgeInsets.symmetric(vertical: 8),
      alignment: Alignment.centerLeft,
      decoration: look.box(look.tint, corner: 6, outlineWidth: 1.5),
      child: FractionallySizedBox(
        widthFactor: share,
        heightFactor: 1,
        child: DecoratedBox(decoration: look.box(look.main.color, corner: 6, outlineWidth: 1.5)),
      ),
    );
  }
}
