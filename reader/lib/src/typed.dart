/// An entry the person typed and the bank's later message about it are one payment. The message's entry stays,
/// because later copies of the message find it again, and it takes over what the person wrote.
library;

/// One entry as the person sees it, with their corrections on top.
class ShownEntry {
  const ShownEntry({
    required this.id,
    required this.kind,
    required this.taka,
    required this.at,
    required this.knownAt,
    this.from,
    this.to,
    this.party,
    this.note,
    this.label,
    this.category,
  });

  factory ShownEntry.fromJson(Map<String, Object?> json) => ShownEntry(
    id: json['id']! as String,
    kind: json['kind']! as String,
    from: json['from_account'] as String?,
    to: json['to_account'] as String?,
    taka: int.parse('${json['taka']}'),
    at: DateTime.parse(json['at']! as String),
    knownAt: DateTime.parse(json['known_at']! as String),
    party: json['party'] as String?,
    note: json['note'] as String?,
    label: json['label'] as String?,
    category: json['category'] as String?,
  );

  final String id;
  final String kind;
  final String? from;
  final String? to;

  /// What it cost in taka, in poisha.
  final int taka;
  final DateTime at;

  /// When the person typed it, or when its first message was saved.
  final DateTime knownAt;
  final String? party;
  final String? note;
  final String? label;
  final String? category;
}

/// A typed entry and the read one it is the same payment as. [changed] lists what the read one takes over.
class TypedPair {
  const TypedPair(this.typed, this.read, this.changed);

  final ShownEntry typed;
  final ShownEntry read;
  final List<String> changed;

  /// A name that only repeats the category says less than the shop in the message.
  String? get party => typed.party != null && typed.party != typed.category ? typed.party : null;

  /// The message may know only one side of a move. The person knew both.
  bool get knowsMore => changed.contains('kind');

  Map<String, Object?> toJson() => {
    'typed': typed.id,
    'read': read.id,
    'changed': changed,
    'party': party,
    'note': typed.note != null && typed.note!.isNotEmpty ? typed.note : null,
    'label': typed.label,
    'kind': knowsMore ? typed.kind : null,
    'from_account': knowsMore ? typed.from : null,
    'to_account': knowsMore ? typed.to : null,
  };
}

/// Pairs each typed entry, oldest first, with the read entry closest in time that is the same payment.
/// [finalId] turns an account that was merged into the one it is part of now.
List<TypedPair> pairTyped(List<ShownEntry> typed, List<ShownEntry> read, String Function(String id) finalId) {
  ShownEntry merged(ShownEntry e) => ShownEntry(
    id: e.id,
    kind: e.kind,
    from: e.from == null ? null : finalId(e.from!),
    to: e.to == null ? null : finalId(e.to!),
    taka: e.taka,
    at: e.at,
    knownAt: e.knownAt,
    party: e.party,
    note: e.note,
    label: e.label,
    category: e.category,
  );
  final free = [for (final e in read) merged(e)];
  final pairs = <TypedPair>[];
  for (final mine in typed.map(merged)) {
    int distance(ShownEntry e) => e.at.difference(mine.at).inMilliseconds.abs();
    // Dart's sort may swap equal ones, so the older place in the list decides last.
    int order(ShownEntry a, ShownEntry b) => distance(a) != distance(b)
        ? distance(a) - distance(b)
        : a.knownAt != b.knownAt
        ? a.knownAt.compareTo(b.knownAt)
        : free.indexOf(a) - free.indexOf(b);
    final fits = free.where((e) => _isSamePayment(mine, e)).toList()..sort(order);
    if (fits.isEmpty) continue;
    final theirs = fits.first;
    free.remove(theirs);
    final knowsMore = mine.from != theirs.from || mine.to != theirs.to;
    pairs.add(
      TypedPair(mine, theirs, [
        if (TypedPair(mine, theirs, const []).party != null) 'party',
        if (mine.note != null && mine.note!.isNotEmpty) 'note',
        if (mine.label != null && mine.label!.isNotEmpty) 'label',
        if (knowsMore) ...['kind', 'from_account', 'to_account'],
      ]),
    );
  }
  return pairs;
}

/// It has to be the same account and amount, at most a day apart. Someone who types a payment after its message came
/// has seen that entry, so then it is a second payment.
bool _isSamePayment(ShownEntry mine, ShownEntry theirs) {
  if (mine.taka != theirs.taka || !theirs.knownAt.isAfter(mine.knownAt)) return false;
  // A typed day has no time, so it says noon.
  if (mine.at.difference(theirs.at).inMilliseconds.abs() > 1.5 * Duration.millisecondsPerDay) return false;
  final sameFrom = mine.from == theirs.from, sameTo = mine.to == theirs.to;
  if (sameFrom && sameTo) return true;
  final isMove = mine.from != null && mine.to != null;
  return isMove && ((sameFrom && theirs.to == null) || (sameTo && theirs.from == null));
}
