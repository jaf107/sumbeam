import 'dart:math';

import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/taka.dart';
import '../shared/small_parts.dart';
import '../shared/tap_area.dart';
import '../money/my_money.dart';
import 'places.dart';

/// The total, and a bar that shows how it is split. Tapping the bar opens the amounts behind it.
class YouHave extends StatefulWidget {
  const YouHave({super.key, required this.data, required this.buttons, required this.onOpen});

  final MyMoney data;

  /// Inbox and settings.
  final Widget buttons;
  final ValueChanged<String> onOpen;

  @override
  State<YouHave> createState() => _YouHaveState();
}

class _YouHaveState extends State<YouHave> {
  bool _isOpen = false;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final have = totalHave(widget.data.accounts);
    final places = placesFor(widget.data.accounts);
    final sentence = _isOpen ? 'Where it is' : whereSentence(places);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(header: true, child: Words('You have', color: look.quietInk)),
            ),
            widget.buttons,
          ],
        ),
        ShrinkToFit(child: Words(showTaka(have), size: WordSize.huge, heavy: true)),
        TapArea(
          onTap: () => setState(() => _isOpen = !_isOpen),
          label: '$sentence. ${_isOpen ? 'Hide' : 'Show'} the amounts',
          child: Column(
            children: [
              const SizedBox(height: 6),
              _SplitBar(places: places, total: have),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 32),
                child: Row(
                  children: [
                    Expanded(
                      child: Words(sentence, size: WordSize.small, color: look.quietInk),
                    ),
                    RotatedBox(
                      quarterTurns: _isOpen ? 2 : 0,
                      child: LineIcon(AppIcon.down, size: 16, color: look.quietInk, thickness: 2),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (_isOpen) ...[
          const SizedBox(height: 6),
          Row(
            spacing: 8,
            children: [for (final (i, place) in places.indexed) Expanded(child: _place(look, places, i, place))],
          ),
          if (widget.data.invested > 0) _investedRow(look),
        ],
      ],
    );
  }

  Widget _place(Look look, List<Place> places, int i, Place place) {
    final amount = place.amount;
    return TapArea(
      onTap: () => widget.onOpen(place.name),
      label: amount == null ? 'Add the ${place.name} amount' : '${place.name}, ${digits(amount)} taka',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 6,
              children: [
                amount == null ? const AlertDot() : Swatch(look.income[_shadeOf(places, amount)].color),
                Flexible(
                  child: Words(place.name, size: WordSize.small, color: look.quietInk),
                ),
              ],
            ),
            ShrinkToFit(child: Words(amount == null ? 'Add' : showTaka(amount), heavy: true)),
          ],
        ),
      ),
    );
  }

  /// Investments can go down, so they are never part of the total.
  Widget _investedRow(Look look) => TapArea(
    onTap: () => widget.onOpen('Invested'),
    label: 'Invested, not in this total, ${digits(widget.data.invested)} taka',
    child: Container(
      constraints: const BoxConstraints(minHeight: 46),
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.only(top: 4),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: look.line)),
      ),
      child: Row(
        spacing: 8,
        children: [
          Expanded(
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                const Words('Invested', heavy: true),
                Words('not in this total', size: WordSize.small, color: look.quietInk),
                ShrinkToFit(child: Words(showTaka(widget.data.invested), heavy: true)),
              ],
            ),
          ),
          LineIcon(AppIcon.right, size: 18, color: look.ink, thickness: 2),
        ],
      ),
    ),
  );
}

class _SplitBar extends StatelessWidget {
  const _SplitBar({required this.places, required this.total});

  final List<Place> places;
  final int total;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return SizedBox(
      height: 10,
      child: Row(
        spacing: 3,
        children: [
          for (final place in places)
            if (place.amount case final amount?)
              Expanded(
                // A tiny part still gets a sliver, so it can be seen.
                flex: max(1, max(amount, total * 0.012).round()),
                child: DecoratedBox(
                  decoration: look.box(look.income[_shadeOf(places, amount)].color, corner: 4, outlineWidth: 1.5),
                  child: const SizedBox.expand(),
                ),
              ),
        ],
      ),
    );
  }
}

/// The largest place gets the strongest shade.
int _shadeOf(List<Place> places, int amount) => min(3, places.where((p) => (p.amount ?? 0) > amount).length);
