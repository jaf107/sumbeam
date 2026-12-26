import 'dart:math';
import 'dart:ui';

import '../look/words.dart';
import '../money/taka.dart';
import 'home_numbers.dart';

const tileGap = 4.0;

/// How wide a text is on the screen.
typedef Measure = double Function(String text, WordSize size);

/// How the words fit in a tile: name above the amount, both on one line, or both small and close together.
enum TileShape { tall, wide, small }

class Tile {
  const Tile(this.group, this.place, this.shape);

  final Group group;
  final Rect place;
  final TileShape shape;
}

/// Fills [space] with one tile per group. More money gets a larger tile, and every name and amount must fit.
///
/// It tries many ways to cut the space, throws away those where words don't fit, and keeps the one whose
/// tiles are closest to a pleasant shape. When nothing fits, the smallest groups are gathered into "3 more".
/// [measure] says how wide a text is, and [textScale] is the text size the person set on their phone.
List<Tile> layOutTiles(List<Group> groups, Size space, {required Measure measure, double textScale = 1}) {
  final total = groups.fold(0, (sum, group) => sum + group.amount);
  if (total <= 0) return [];

  for (var count = min(7, groups.length); count >= 1; count--) {
    final rest = groups.sublist(count);
    // "1 more" would take the place of the tile it hides.
    if (rest.length == 1) continue;
    final shown = [...groups.take(count), if (rest.isNotEmpty) _gather(rest)];
    final best = _bestLayout([for (final group in shown) _Words(group, measure, textScale)], total, space);
    if (best != null) return best;
  }
  return [Tile(Group(name: groups.first.name, amount: total), Offset.zero & space, TileShape.tall)];
}

Group _gather(List<Group> rest) => Group(
  name: '${rest.length} more',
  amount: rest.fold(0, (sum, group) => sum + group.amount),
  smaller: [for (final group in rest) group.name],
);

List<Tile>? _bestLayout(List<_Words> groups, int total, Size space) {
  List<Tile>? best;
  var bestPenalty = double.infinity;

  // A tiny group may get more room than it deserves, or its name would never fit. Larger lifts cost more.
  for (final smallest in const [0.0, 0.05, 0.08, 0.11, 0.15, 0.18, 0.22, 0.26]) {
    final parts = [for (final words in groups) _Part(words, max(words.group.amount / total, smallest))]
      ..sort((a, b) => b.share.compareTo(a.share));

    // There is one cut fewer than there are tiles, and each cut goes across or down.
    for (var cuts = 0; cuts < 1 << (parts.length - 1); cuts++) {
      final tiles = <Tile>[];
      if (!_Cutter(cuts, tiles).fill(parts, Offset.zero & space)) continue;
      final penalty = smallest * 20 + _penalty(tiles, space);
      if (penalty < bestPenalty) {
        bestPenalty = penalty;
        best = tiles;
      }
    }
  }
  return best;
}

class _Part {
  const _Part(this.words, this.share);

  final _Words words;
  final double share;
}

/// Splits the space in two again and again. Each binary digit of [_cuts] says which way one cut goes.
class _Cutter {
  _Cutter(this._cuts, this._tiles);

  int _cuts;
  final List<Tile> _tiles;

  /// Returns false as soon as some words don't fit.
  bool fill(List<_Part> parts, Rect space) {
    if (parts.length == 1) {
      final words = parts.single.words;
      final shape = words.shapeIn(space.size);
      if (shape == null) return false;
      _tiles.add(Tile(words.group, space, shape));
      return true;
    }

    final total = _shares(parts);
    var count = 1;
    var first = parts.first.share;
    while (count < parts.length - 1 && (first + parts[count].share - total / 2).abs() < (first - total / 2).abs()) {
      first += parts[count].share;
      count++;
    }

    final sideBySide = _cuts.isOdd;
    _cuts >>= 1;
    final Rect one, two;
    if (sideBySide) {
      final width = (space.width - tileGap) * first / total;
      one = Rect.fromLTWH(space.left, space.top, width, space.height);
      two = Rect.fromLTRB(one.right + tileGap, space.top, space.right, space.bottom);
    } else {
      final height = (space.height - tileGap) * first / total;
      one = Rect.fromLTWH(space.left, space.top, space.width, height);
      two = Rect.fromLTRB(space.left, one.bottom + tileGap, space.right, space.bottom);
    }
    return fill(parts.sublist(0, count), one) && fill(parts.sublist(count), two);
  }
}

double _shares(List<_Part> parts) => parts.fold(0, (sum, part) => sum + part.share);

/// A group's name and amount, measured once and then tried in many tiles.
class _Words {
  _Words(this.group, Measure measure, this._textScale)
    : _tallName = measure(group.name, WordSize.body),
      _tallAmount = measure(showTaka(group.amount), WordSize.heading),
      _name = measure(group.name, WordSize.small),
      _amount = measure(showTaka(group.amount), WordSize.small);

  final Group group;
  final double _textScale;
  final double _tallName;
  final double _tallAmount;
  final double _name;
  final double _amount;

  /// Which shape the words fit in, or null when they don't. The numbers added are the space around the words.
  TileShape? shapeIn(Size tile) {
    final height = tile.height / _textScale;
    if (height >= 65 && tile.width >= max(_tallName, _tallAmount) + 26) return TileShape.tall;
    if (height >= 30 && tile.width >= _name + _amount + 50) return TileShape.wide;
    if (height >= 46 && tile.width >= max(_name, _amount) + 22) return TileShape.small;
    return null;
  }
}

/// Lower is better.
double _penalty(List<Tile> tiles, Size space) {
  var penalty = 0.0;
  for (final tile in tiles) {
    final size = tile.place.size;
    // 1.3 times as wide as high looks best. Being off matters more for a large tile.
    final offShape = max(size.width / size.height / 1.3, 1.3 * size.height / size.width);
    penalty += offShape * (_area(tile) / (space.width * space.height) + 0.08);
    // Less money in a clearly larger tile would mislead.
    penalty += 9 * tiles.where((t) => tile.group.amount > t.group.amount && _area(tile) < _area(t) * 0.97).length;
  }
  return penalty;
}

double _area(Tile tile) => tile.place.width * tile.place.height;
