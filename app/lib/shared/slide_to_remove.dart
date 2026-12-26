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

class _SlideToRemoveState extends State<SlideToRemove> {
  static const _buttonWidth = 96.0;

  double _slid = 0;
  bool _isDragging = false;

  void _drag(DragUpdateDetails finger) => setState(() {
    _isDragging = true;
    _slid = (_slid - finger.primaryDelta!).clamp(0, _buttonWidth);
  });

  /// Past the middle it opens, before it closes.
  void _letGo() => setState(() {
    _isDragging = false;
    _slid = _slid > _buttonWidth / 2 ? _buttonWidth : 0;
  });

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final speed = _isDragging || MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 200);
    return ClipRect(
      clipper: Room.of(context).isWide ? const _PastTheSides() : null,
      child: GestureDetector(
        onHorizontalDragUpdate: _drag,
        onHorizontalDragEnd: (_) => _letGo(),
        onHorizontalDragCancel: _letGo,
        child: Stack(
          children: [
            if (_slid > 0)
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                width: _buttonWidth,
                child: TapArea(
                  onTap: () {
                    setState(() => _slid = 0);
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
            AnimatedContainer(
              duration: speed,
              transform: Matrix4.translationValues(-_slid, 0, 0),
              color: look.card,
              child: widget.child,
            ),
          ],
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
