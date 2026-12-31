import 'package:flutter/widgets.dart';

import '../look/look.dart';
import '../look/words.dart';

/// Shows one of [children] and keeps room for the highest of them, so a change of [index] moves nothing below it.
///
/// The others are measured but not drawn, and can't be tapped, reached with a keyboard or read out.
class SameHeight extends StatelessWidget {
  const SameHeight({
    super.key,
    required this.index,
    required this.children,
    this.alignment = AlignmentDirectional.topStart,
  });

  final int index;
  final List<Widget> children;

  /// Where a lower child sits in the room.
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) => IndexedStack(
    index: index,
    alignment: alignment,
    sizing: StackFit.passthrough,
    clipBehavior: Clip.none,
    children: children,
  );
}

/// Quiet words that change while the page is open. [others] are what else they may say.
class SteadyText extends StatelessWidget {
  const SteadyText(this.text, {super.key, required this.others});

  final String text;
  final List<String> others;

  @override
  Widget build(BuildContext context) => SameHeight(
    index: 0,
    children: [
      for (final one in [text, ...others]) Paragraph(one, color: Look.of(context).quietInk),
    ],
  );
}
