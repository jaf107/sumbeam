import 'package:material_ui/material_ui.dart';
import 'package:flutter/gestures.dart';

/// Since iOS 26 an iPhone goes back with a swipe from anywhere on a page. Flutter's own swipe starts only at the
/// left edge, so this adds the rest of the page.
///
/// It never closes a page that blocks going back on purpose: a page for typing, opened over the whole screen, and a
/// page with a `PopScope` that says no, such as a setup step or the second page of a new account.
class SwipeBackAnywhere extends PageTransitionsBuilder {
  const SwipeBackAnywhere();

  /// The usual iPhone slide, with its swipe from the edge.
  static final _edge = const PageTransitionsTheme().builders[TargetPlatform.iOS]!;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => _edge.buildTransitions(
    route,
    context,
    animation,
    secondaryAnimation,
    route.fullscreenDialog ? child : _SwipeBack(route: route, child: child),
  );
}

class _SwipeBack extends StatelessWidget {
  const _SwipeBack({required this.route, required this.child});

  final PageRoute<dynamic> route;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return RawGestureDetector(
      // It sits around the page, so a row that slides by itself gets the drag first.
      gestures: {
        _BackDrag: GestureRecognizerFactoryWithHandlers<_BackDrag>(() => _BackDrag(route), (drag) {
          drag
            ..onStart = ((_) => route.handleStartBackGesture(progress: 1))
            ..onUpdate = ((move) => route.handleUpdateBackGestureProgress(
              progress: (route.animation!.value - move.primaryDelta! / width).clamp(0, 1),
            ))
            ..onEnd = ((end) => _letGo(end.velocity.pixelsPerSecond.dx / width));
        }),
      },
      child: child,
    );
  }

  /// Like the swipe from the edge: a quick flick decides, or else how far the page went.
  void _letGo(double speed) {
    final goesBack = speed.abs() >= 1 ? speed > 0 : route.animation!.value < 0.5;
    goesBack ? route.handleCommitBackGesture() : route.handleCancelBackGesture();
  }
}

/// A drag across that joins only while the page may go back, so a page that can't leaves the drag to others.
class _BackDrag extends HorizontalDragGestureRecognizer {
  _BackDrag(this.route);

  final PageRoute<dynamic> route;

  @override
  bool isPointerAllowed(PointerEvent event) => route.popGestureEnabled && super.isPointerAllowed(event);
}
