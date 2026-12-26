import 'package:flutter/widgets.dart';

import '../look/look.dart';

/// A bar cut into parts, each as wide as its amount. The first part gets the strongest shade.
class ShareBar extends StatelessWidget {
  const ShareBar({super.key, required this.amounts, required this.shades});

  final List<int> amounts;
  final List<Fill> shades;

  /// The shade of one part, for whatever stands beside the bar to use too.
  static Fill shadeAt(int i, List<Fill> shades) => shades[i.clamp(0, shades.length - 1)];

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: SizedBox(
        height: 12,
        child: Row(
          spacing: 4,
          children: [
            for (final (i, amount) in amounts.indexed)
              Expanded(
                flex: amount,
                child: DecoratedBox(
                  decoration: look.box(shadeAt(i, shades).color, corner: 3, outlineWidth: 1.5),
                  child: const SizedBox.expand(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
