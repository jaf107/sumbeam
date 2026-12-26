import 'package:flutter/widgets.dart';

/// Where a card can fly to when it leaves.
enum Way {
  right(Offset(460, 0)),
  left(Offset(-460, 0)),
  up(Offset(0, -820));

  const Way(this.offset);

  final Offset offset;
}

/// A card that follows the finger. Let go far enough to one side and it flies off, otherwise it comes back.
class SwipeCard extends StatefulWidget {
  const SwipeCard({super.key, required this.canSwipe, required this.onSwiped, required this.builder});

  /// When false the card only gives a little, which shows that swiping doesn't answer this one.
  final bool canSwipe;

  /// Called after the card has flown off.
  final ValueChanged<Way> onSwiped;

  /// Gets how far the card is from the middle, to the right when above zero.
  final Widget Function(double distance) builder;

  @override
  State<SwipeCard> createState() => SwipeCardState();
}

class SwipeCardState extends State<SwipeCard> with SingleTickerProviderStateMixin {
  static const _farEnough = 100.0;

  late final AnimationController _flight;
  Offset _place = Offset.zero;
  Offset _start = Offset.zero;
  Offset _end = Offset.zero;

  @override
  void initState() {
    super.initState();
    _flight = AnimationController(vsync: this, duration: const Duration(milliseconds: 220));
    _flight.addListener(() {
      final part = Curves.easeOut.transform(_flight.value);
      setState(() => _place = Offset.lerp(_start, _end, part)!);
    });
  }

  @override
  void dispose() {
    _flight.dispose();
    super.dispose();
  }

  Future<void> _moveTo(Offset end) async {
    _start = _place;
    _end = end;
    await _flight.forward(from: 0);
  }

  /// Also used by the buttons below the card, so both ways of answering look the same.
  Future<void> flyOff(Way way) async {
    if (_flight.isAnimating) return;
    // Some people ask their phone for less movement.
    if (!MediaQuery.disableAnimationsOf(context)) await _moveTo(way.offset);
    if (!mounted) return;
    widget.onSwiped(way);
    // Some answers ask one thing more. The card is back in place for that.
    setState(() => _place = Offset.zero);
  }

  void _drag(DragUpdateDetails finger) {
    if (_flight.isAnimating) return;
    setState(() => _place += Offset(finger.delta.dx / (widget.canSwipe ? 1 : 6), 0));
  }

  void _letGo(DragEndDetails _) {
    if (_flight.isAnimating) return;
    if (widget.canSwipe && _place.dx.abs() > _farEnough) {
      flyOff(_place.dx > 0 ? Way.right : Way.left);
    } else {
      _moveTo(Offset.zero);
    }
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onHorizontalDragUpdate: _drag,
    onHorizontalDragEnd: _letGo,
    child: Transform.translate(
      offset: _place,
      child: Transform.rotate(angle: _place.dx / 1600, child: widget.builder(_place.dx)),
    ),
  );
}
