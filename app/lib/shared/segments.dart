import 'package:flutter/widgets.dart';

import '../look/look.dart';
import '../look/words.dart';
import 'small_parts.dart';
import 'tap_area.dart';

/// One option in [Segments]. [T] is whatever the screen uses to tell its options apart.
class Segment<T> {
  const Segment(this.value, this.name, {this.swatch});

  final T value;
  final String name;

  /// A small square in this colour, when the option stands for a colour in a chart.
  final Color? swatch;
}

/// A row of options where exactly one is on.
class Segments<T> extends StatelessWidget {
  const Segments({super.key, required this.options, required this.current, required this.onChoose});

  final List<Segment<T>> options;
  final T current;
  final ValueChanged<T> onChoose;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      decoration: look.box(look.tint),
      child: Row(children: [for (final option in options) Expanded(child: _option(look, option))]),
    );
  }

  Widget _option(Look look, Segment<T> option) {
    final isCurrent = option.value == current;
    final swatch = option.swatch;
    return TapArea(
      onTap: () => onChoose(option.value),
      label: option.name,
      isChosen: isCurrent,
      child: Container(
        constraints: const BoxConstraints(minHeight: 38),
        margin: const EdgeInsets.symmetric(vertical: 3),
        decoration: BoxDecoration(
          color: isCurrent ? look.chosen.color : null,
          borderRadius: BorderRadius.circular(look.innerCorner),
        ),
        child: ShrinkToFit(
          alignment: Alignment.center,
          child: Row(
            spacing: 6,
            children: [
              if (swatch != null) Swatch(swatch),
              Words(option.name, heavy: isCurrent, color: isCurrent ? look.chosen.text : look.ink),
            ],
          ),
        ),
      ),
    );
  }
}
