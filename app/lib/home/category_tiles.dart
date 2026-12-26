import 'package:flutter/widgets.dart';

import '../look/look.dart';
import '../look/words.dart';
import '../money/taka.dart';
import '../shared/tap_area.dart';
import 'home_choice.dart';
import 'home_numbers.dart';
import 'tile_layout.dart';

/// Where the money went. More money, larger and stronger tile.
class CategoryTiles extends StatelessWidget {
  const CategoryTiles({
    super.key,
    required this.numbers,
    this.height = 184,
    required this.onFilter,
    required this.onView,
  });

  final HomeNumbers numbers;
  final double height;
  final ValueChanged<Filter> onFilter;
  final ValueChanged<MoneyView> onView;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final groups = numbers.groups;
    final total = groups.fold(0, (sum, group) => sum + group.amount);
    final textScale = MediaQuery.textScalerOf(context).scale(15) / 15;
    final still = MediaQuery.disableAnimationsOf(context);
    final height = this.height * textScale;

    if (groups.isEmpty) {
      return SizedBox(
        height: height,
        child: Paragraph(numbers.emptyText, color: look.quietInk),
      );
    }
    return LayoutBuilder(
      builder: (context, space) {
        final tiles = layOutTiles(
          groups,
          Size(space.maxWidth, height),
          measure: (text, size) => widthOf(context, text, size),
          textScale: textScale,
        )..sort((a, b) => b.group.amount.compareTo(a.group.amount));
        final shades = numbers.choice.view == MoneyView.income ? look.income : look.spending;
        var rank = 0;
        return SizedBox(
          height: height,
          child: Stack(
            children: [
              for (final tile in tiles)
                AnimatedPositioned.fromRect(
                  key: ValueKey(tile.group.name),
                  rect: tile.place,
                  duration: still ? Duration.zero : const Duration(milliseconds: 280),
                  curve: Curves.ease,
                  child: _TileView(
                    tile: tile,
                    fill: _isKept(tile.group) ? look.income[0] : shades[rank < 4 ? rank++ : 4],
                    percent: (tile.group.amount / total * 100).round(),
                    onTap: () => _open(tile.group),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  bool _isKept(Group group) => numbers.isBoth && group.name == Group.kept;

  void _open(Group group) {
    final choice = numbers.choice;
    if (_isKept(group)) return onView(MoneyView.income);
    // Nothing smaller to show inside a shop.
    if (choice.shop != null) return;
    if (choice.category != null && numbers.groups.length < 2) return;
    if (group.smaller.isNotEmpty) {
      return onFilter(SmallerOnes(group.smaller, areShops: choice.category != null));
    }
    onFilter(choice.category == null ? InCategory(group.name) : AtShop(group.name));
  }
}

class _TileView extends StatelessWidget {
  const _TileView({required this.tile, required this.fill, required this.percent, required this.onTap});

  final Tile tile;
  final Fill fill;
  final int percent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Tile(:group, :shape) = tile;
    Words name(WordSize size) => Words(group.name, size: size, heavy: true, color: fill.text);
    Words amount(WordSize size) => Words(showTaka(group.amount), size: size, heavy: true, color: fill.text);
    return TapArea(
      onTap: onTap,
      label: '${group.name}, ${digits(group.amount)} taka, $percent percent',
      child: Container(
        decoration: Look.of(context).box(fill.color),
        // While a tile grows into place its words may not fit yet, so they are cut instead of overflowing.
        clipBehavior: Clip.hardEdge,
        child: OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: tile.place.width,
          maxWidth: tile.place.width,
          minHeight: tile.place.height,
          maxHeight: tile.place.height,
          child: switch (shape) {
            TileShape.tall => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [name(WordSize.body), amount(WordSize.heading)],
              ),
            ),
            TileShape.wide => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(child: name(WordSize.small)),
                  amount(WordSize.small),
                ],
              ),
            ),
            TileShape.small => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [name(WordSize.small), amount(WordSize.small)],
              ),
            ),
          },
        ),
      ),
    );
  }
}
