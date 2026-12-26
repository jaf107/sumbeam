import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../look/look.dart';

/// The background of every page.
class PageFrame extends StatelessWidget {
  const PageFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    // Tells the phone to draw its clock and battery in a colour that can be read on our page.
    return AnnotatedRegion(
      value: look.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: ColoredBox(
        color: look.page,
        // Until the tablet screens are built, a wide window shows the phone layout in the middle.
        child: Center(
          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 480), child: child),
        ),
      ),
    );
  }
}
