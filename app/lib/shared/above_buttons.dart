import 'dart:math';

import 'package:flutter/widgets.dart';

import 'small_window.dart';

/// What a page says or asks, with its buttons under it.
///
/// On a phone the buttons stay at the bottom, in reach of a thumb. In a wide window that would leave them far from the
/// text they belong to, so there they follow it, and both sit in the middle.
///
/// When there is too little height for both, such as on a phone held sideways, everything scrolls together.
class AboveButtons extends StatelessWidget {
  const AboveButtons({super.key, required this.content, required this.buttons, this.hasNumberKeys = false});

  /// Has to scroll, since it gets no more height than the buttons leave.
  final Widget content;
  final List<Widget> buttons;

  /// Whether the large number keys are among the [buttons]. They need more height.
  final bool hasNumberKeys;

  /// Tablets and computers. Smaller windows are treated as a phone.
  static bool isWide(BuildContext context) => MediaQuery.sizeOf(context).width >= 600;

  @override
  Widget build(BuildContext context) {
    final isWindow = InWindow.of(context);
    final both = Column(
      // A small window is only as high as what is in it.
      mainAxisSize: isWindow ? MainAxisSize.min : MainAxisSize.max,
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Always the same widget, so that typed words survive when the window changes size.
        Flexible(fit: isWide(context) ? FlexFit.loose : FlexFit.tight, child: content),
        ...buttons,
      ],
    );
    if (isWindow) return both;
    // The keys and the button under them are 292 high. Other buttons grow with the size of the text. Two buttons and a
    // link, as on the first page, leave a little room for the words.
    final least = hasNumberKeys ? 400.0 : 300 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6).toDouble();
    return LayoutBuilder(
      builder: (_, place) => SingleChildScrollView(
        child: SizedBox(height: max(place.maxHeight, least), child: both),
      ),
    );
  }
}
