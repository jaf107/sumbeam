import 'package:flutter/widgets.dart';

import '../look/look.dart';
import '../look/words.dart';
import 'room.dart';
import 'tap_area.dart';

/// A row that slides to the left and shows a Remove button behind it.
class SlideToRemove extends StatefulWidget {
  const SlideToRemove({super.key, required this.label, required this.onRemove, required this.child});

  final String label;
  final VoidCallback onRemove;
  final Widget child;

  @override
  State<SlideToRemove> createState() => _SlideToRemoveState();
}

class _SlideToRemoveState extends State<SlideToRemove> with SingleTickerProviderStateMixin {
  static const _buttonWidth = 96.0;

  /// How far the row is open: 0 is closed, 1 shows the whole button.
  late final _open = AnimationController(vsync: this, duration: const Duration(milliseconds: 250));

  @override
  void dispose() {
    _open.dispose();
    super.dispose();
  }

  // The controller keeps the value between 0 and 1.
  void _drag(DragUpdateDetails finger) => _open.value -= finger.primaryDelta! / _buttonWidth;

  /// A quick flick decides, or else past the middle it opens, before it closes.
  void _letGo([DragEndDetails? end]) {
    final speed = end?.primaryVelocity ?? 0;
    _settle(speed.abs() > 300 ? speed < 0 : _open.value > 0.5);
  }

  void _settle(bool open) {
    final to = open ? 1.0 : 0.0;
    // Some people ask their phone for less movement.
    MediaQuery.disableAnimationsOf(context) ? _open.value = to : _open.animateTo(to, curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return ClipRect(
      clipper: Room.of(context).isWide ? const _PastTheSides() : null,
      child: GestureDetector(
        onHorizontalDragUpdate: _drag,
        onHorizontalDragEnd: _letGo,
        onHorizontalDragCancel: _letGo,
        child: AnimatedBuilder(
          animation: _open,
          // The row is built once, and only moves while it slides.
          child: ColoredBox(color: look.card, child: widget.child),
          builder: (context, row) => Stack(
            children: [
              // The button stays until the row has covered it again.
              if (_open.value > 0)
                Positioned(
                  right: 0,
                  top: 0,
                  bottom: 0,
                  width: _buttonWidth,
                  child: TapArea(
                    onTap: () {
                      _settle(false);
                      widget.onRemove();
                    },
                    label: widget.label,
                    child: Container(
                      color: look.spending[1].color,
                      alignment: Alignment.center,
                      child: Words('Remove', heavy: true, color: look.spending[1].text),
                    ),
                  ),
                ),
              Transform.translate(offset: Offset(-_open.value * _buttonWidth, 0), child: row),
            ],
          ),
        ),
      ),
    );
  }
}

/// Leaves room for the colour of an open row, which is a little wider than the row.
class _PastTheSides extends CustomClipper<Rect> {
  const _PastTheSides();

  @override
  Rect getClip(Size size) => Rect.fromLTRB(-14, 0, size.width + 14, size.height);

  @override
  bool shouldReclip(_PastTheSides old) => false;
}
