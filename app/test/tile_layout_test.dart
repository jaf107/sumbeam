import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/home/home_numbers.dart';
import 'package:sumbeam/home/tile_layout.dart';
import 'package:sumbeam/look/words.dart';

const _space = Size(350, 184);

/// Close to the real widths, without needing a font.
double _measure(String text, WordSize size) => text.length * (size == WordSize.small ? 7.4 : 8.6);

List<Tile> _layOut(List<Group> groups, [Size space = _space]) => layOutTiles(groups, space, measure: _measure);

Group _group(String name, int taka) => Group(name: name, amount: taka * 100);

void main() {
  test('nothing spent, no tiles', () => expect(_layOut([]), isEmpty));

  test('one category fills the space', () {
    expect(_layOut([_group('Food', 500)]).single.place, Offset.zero & _space);
  });

  test('many small ones are gathered, and no money is lost', () {
    final groups = [for (var i = 0; i < 14; i++) _group('Category $i', 1000 - i * 50)];
    final tiles = _layOut(groups);
    final gathered = tiles.singleWhere((t) => t.group.smaller.isNotEmpty).group;
    expect(gathered.name, '${gathered.smaller.length} more');
    expect(_sum(tiles.map((t) => t.group)), _sum(groups));
  });

  test('random spending always fills the space without overlaps', () {
    final random = Random(1);
    const names = [
      'Food',
      'Shopping',
      'Bills',
      'Transport',
      'Health',
      'Household',
      'Gas and service charge',
      'বাজার',
      'Fun',
    ];
    for (var run = 0; run < 150; run++) {
      final groups = [
        for (final name in names.take(1 + random.nextInt(names.length)))
          _group(name, 1 + pow(10, random.nextDouble() * 5).round()),
      ]..sort((a, b) => b.amount.compareTo(a.amount));
      final space = Size(280 + random.nextInt(170).toDouble(), 184);
      final tiles = _layOut(groups, space);
      final reason = '${[for (final g in groups) '${g.name} ${g.amount}']} in $space';

      expect(_sum(tiles.map((t) => t.group)), _sum(groups), reason: reason);
      for (final (i, tile) in tiles.indexed) {
        expect((Offset.zero & space).inflate(0.01).contains(tile.place.bottomRight), isTrue, reason: reason);
        for (final other in tiles.skip(i + 1)) {
          expect(tile.place.deflate(0.01).overlaps(other.place), isFalse, reason: reason);
        }
      }
    }
  });
}

int _sum(Iterable<Group> groups) => groups.fold(0, (sum, group) => sum + group.amount);
