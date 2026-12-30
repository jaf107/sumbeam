/// How a card's limit works (CC19): one limit, or a taka part and a dollar part. The alerts show it, and the Inbox
/// asks when they don't. The ledger and the app both use this, on entries as they are saved.
library;

/// What each foreign purchase on [card] says about its limit, oldest first. An alert that names the currency of the
/// amount left says it: taka means one limit ("one"), another currency means two parts ("parts").
List<({String entry, String kind})> limitHints(Iterable<Map<String, Object?>> entries, String card) => [
  for (final e in _foreignPurchases(entries, card))
    if ([
          ...?(e['card_left'] as List?),
        ].cast<Map<String, Object?>>().where((left) => left['account'] == card && left['named'] == true).firstOrNull
        case final left?)
      (entry: e['key']! as String, kind: left['currency'] == 'BDT' ? 'one' : 'parts'),
];

/// The kind the alerts showed first. The person's own choice always wins over it.
String? guessedLimitKind(Iterable<Map<String, Object?>> entries, String card) =>
    limitHints(entries, card).firstOrNull?.kind;

/// Asks "Does this card have a dollar limit?" for each open card in [kinds] (by id, with the kind the person chose):
/// when it has a foreign purchase but no alert said the kind and the person didn't either, or when the newest alert
/// points to the other kind. Never for a card with no foreign purchase. Its key holds that alert, so once answered it
/// asks again only when a newer alert disagrees. Kinds never change without the person.
List<Map<String, Object?>> limitKindQuestions(List<Map<String, Object?>> entries, Map<String, String?> kinds) {
  final asked = <Map<String, Object?>>[];
  for (final MapEntry(key: card, value: chosen) in kinds.entries) {
    final last = _foreignPurchases(entries, card).lastOrNull;
    if (last == null) continue;
    final hints = limitHints(entries, card);
    final kind = chosen ?? hints.firstOrNull?.kind;
    if (kind == null) {
      asked.add(_ask('limit_kind:$card', card, last['key']! as String));
    } else if (hints.isNotEmpty && hints.last.kind != kind) {
      asked.add(_ask('limit_kind:$card:${hints.last.entry}', card, hints.last.entry));
    }
  }
  return asked;
}

Map<String, Object?> _ask(String key, String card, String entry) => {
  'key': key,
  'type': 'limit_kind',
  'detail': {'account': card, 'entry': entry},
  'about': [entry],
};

List<Map<String, Object?>> _foreignPurchases(Iterable<Map<String, Object?>> entries, String card) => [
  for (final e in entries)
    if (e['from_account'] == card && e['kind'] == 'spend' && e['currency'] != 'BDT') e,
]..sort((a, b) => DateTime.parse(a['happened_at']! as String).compareTo(DateTime.parse(b['happened_at']! as String)));
