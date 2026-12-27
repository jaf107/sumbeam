/// The words of a message that decided how it was read, and where they stand.
library;

import 'types.dart';

/// What a piece of a message decided.
enum PieceKind {
  /// Whether it was spending, income or a move.
  kind,
  amount,

  /// The shop or person.
  shop,

  /// The number of an account or card.
  account,

  /// The word that makes that number a credit card.
  card,
  date,
  balance,
}

class Piece {
  const Piece(this.what, this.words, this.start, this.end, {this.says});

  final PieceKind what;
  final String words;

  /// Positions in [MarkedText.text]. The [end] isn't included.
  final int start;
  final int end;

  /// What the words mean, for [PieceKind.kind].
  final Kind? says;

  Map<String, Object?> toJson() => {'what': what.name, 'words': words, 'says': ?says?.code, 'start': start, 'end': end};
}

/// A message in a readable form, one "label: value" on each line, and what was used of it.
class MarkedText {
  const MarkedText(this.text, this.pieces);

  final String text;
  final List<Piece> pieces;

  Map<String, Object?> toJson() => {'text': text, 'pieces': pieces};
}

typedef Place = ({int start, int end});

/// Called with every piece that is used.
typedef Use = void Function(PieceKind what, Place place, {Kind? says});

/// The value of a "label: value" line, without the space around it.
Place afterLabel(RegExpMatch row) {
  final line = row[0]!;
  final end = line.trimRight().length;
  final value = line.substring(line.indexOf(':') + 1, end).trimLeft();
  return (start: row.start + end - value.length, end: row.start + end);
}

/// A text on one line, which still knows where each letter was before.
class Flat {
  Flat(String text) {
    final line = StringBuffer();
    var isSpace = true;
    for (final m in RegExp(r'\s+|\S').allMatches(text)) {
      final isGap = m[0]!.trim().isEmpty;
      if (isGap && isSpace) continue;
      line.write(isGap ? ' ' : m[0]);
      _places.add(m.start);
      isSpace = isGap;
    }
    words = line.toString().trimRight();
  }

  late final String words;
  final _places = <int>[];

  /// Where these letters stand in the text itself.
  Place place(int start, int end) => (start: _places[start], end: _places[end - 1] + 1);
}
