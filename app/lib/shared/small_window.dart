import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../look/look.dart';
import 'room.dart';

/// Opens [page] in a small window in the middle, where a phone would show it on the whole screen.
///
/// Only its cross and Escape close it, because a click beside it would lose what was typed.
Future<void> openWindow(BuildContext context, WidgetBuilder page) => _open(
  context,
  isEasyToClose: false,
  (window) => Room.of(window).isWide ? _Window(child: page(window)) : page(window),
);

/// Opens a question or a few choices in the middle. A click beside it closes it, since nothing is lost.
Future<void> openChoiceWindow(BuildContext context, WidgetBuilder content) =>
    _open(context, isEasyToClose: true, (window) => _Window(width: 440, child: content(window)));

Future<void> _open(BuildContext context, WidgetBuilder content, {required bool isEasyToClose}) {
  final look = Look.of(context);
  return Navigator.of(context, rootNavigator: true).push(
    RawDialogRoute<void>(
      barrierDismissible: isEasyToClose,
      barrierColor: look.veil,
      barrierLabel: 'Close',
      transitionDuration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 150),
      pageBuilder: (window, _, _) => CallbackShortcuts(
        bindings: {const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.maybePop(window)},
        // Something in here always listens, also after a click beside a text box. Otherwise Escape would do nothing.
        child: FocusScope(autofocus: true, child: content(window)),
      ),
    ),
  );
}

/// Tells the page inside that it isn't on the whole screen.
class InWindow extends InheritedWidget {
  const InWindow({super.key, required super.child});

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<InWindow>() != null;

  @override
  bool updateShouldNotify(InWindow old) => false;
}

class _Window extends StatelessWidget {
  const _Window({this.width = 420, required this.child});

  final double width;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final system = MediaQuery.paddingOf(context);
    final corners = BorderRadius.circular(24);
    return Padding(
      // A tablet's keyboard pushes the window up.
      padding: EdgeInsets.fromLTRB(16, system.top + 16, 16, max(system.bottom, keyboard) + 16),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: width, maxHeight: 752),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: corners,
              border: look.outline == null ? null : Border.all(color: look.outline!, width: 2),
            ),
            child: ClipRRect(
              borderRadius: corners,
              child: ColoredBox(
                color: look.page,
                child: InWindow(
                  child: MediaQuery.removePadding(context: context, removeTop: true, removeBottom: true, child: child),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
