import 'package:material_ui/material_ui.dart';

import '../look/look.dart';

/// Makes anything tappable: it dims while pressed, shows a ring for keyboards, and tells screen readers what it is.
class TapArea extends StatefulWidget {
  const TapArea({super.key, required this.onTap, required this.label, this.isChosen, this.isOn, required this.child});

  final VoidCallback onTap;

  /// What a screen reader says. It replaces the words inside [child].
  final String label;

  /// For a choice among several: whether this one is on.
  final bool? isChosen;

  /// For a switch.
  final bool? isOn;
  final Widget child;

  @override
  State<TapArea> createState() => _TapAreaState();
}

class _TapAreaState extends State<TapArea> {
  bool _isPressed = false;
  bool _hasFocus = false;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Semantics(
      container: true,
      button: true,
      label: widget.label,
      selected: widget.isChosen,
      toggled: widget.isOn,
      onTap: widget.onTap,
      excludeSemantics: true,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onShowFocusHighlight: (hasFocus) => setState(() => _hasFocus = hasFocus),
        actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => widget.onTap())},
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onTapDown: (_) => setState(() => _isPressed = true),
          onTapUp: (_) => setState(() => _isPressed = false),
          onTapCancel: () => setState(() => _isPressed = false),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(look.corner),
              border: _hasFocus ? Border.all(color: look.income[1].color, width: 3) : null,
            ),
            child: Opacity(opacity: _isPressed ? 0.6 : 1, child: widget.child),
          ),
        ),
      ),
    );
  }
}
