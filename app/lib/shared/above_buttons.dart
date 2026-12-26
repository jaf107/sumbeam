import 'package:flutter/widgets.dart';

import 'small_window.dart';

/// What a page says or asks, with its buttons under it.
///
/// On a phone the buttons stay at the bottom, in reach of a thumb. In a wide window that would leave them far from the
/// text they belong to, so there they follow it, and both sit in the middle.
class AboveButtons extends StatelessWidget {
  const AboveButtons({super.key, required this.content, required this.buttons});

  /// Has to scroll, since it gets no more height than the buttons leave.
  final Widget content;
  final List<Widget> buttons;

  /// Tablets and computers. Smaller windows are treated as a phone.
  static bool isWide(BuildContext context) => MediaQuery.sizeOf(context).width >= 600;

  @override
  Widget build(BuildContext context) => Column(
    // A small window is only as high as what is in it.
    mainAxisSize: InWindow.of(context) ? MainAxisSize.min : MainAxisSize.max,
    mainAxisAlignment: MainAxisAlignment.center,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      // Always the same widget, so that typed words survive when the window changes size.
      Flexible(fit: isWide(context) ? FlexFit.loose : FlexFit.tight, child: content),
      ...buttons,
    ],
  );
}
