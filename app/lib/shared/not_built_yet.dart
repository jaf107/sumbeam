import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import 'bottom_bar.dart';
import 'tap_area.dart';

/// Stands in for every screen that is still to come. Delete this file when the last one is built.
class NotBuiltYet extends StatelessWidget {
  const NotBuiltYet(this.name, {super.key, this.onBack});

  final String name;

  /// Null on a tab, which has nothing to go back to.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return ColoredBox(
      color: look.page,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, pageTop(context) - 12, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (onBack case final onBack?)
              TapArea(
                onTap: onBack,
                label: 'Back',
                child: SizedBox(
                  height: 44,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 6,
                    children: [
                      LineIcon(AppIcon.left, size: 22, color: look.ink, thickness: 2),
                      const Words('Back', heavy: true),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 12),
            Words(name, size: WordSize.title, heavy: true),
            const SizedBox(height: 4),
            Words('This screen isn’t built yet.', color: look.quietInk),
          ],
        ),
      ),
    );
  }
}
