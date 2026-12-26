import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../look/look.dart';
import 'small_window.dart';

/// The background of every page.
class PageFrame extends StatelessWidget {
  const PageFrame({super.key, this.width = 480, required this.child});

  /// The widest it gets. In a wider window it stays in the middle.
  final double width;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    // Tells the phone to draw its clock and battery in a colour that can be read on our page.
    return AnnotatedRegion(
      value: look.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: ColoredBox(
        color: look.page,
        // A small window is already as wide as it should be, and as high as what is in it.
        child: InWindow.of(context)
            ? child
            : Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: width),
                  child: child,
                ),
              ),
      ),
    );
  }
}
