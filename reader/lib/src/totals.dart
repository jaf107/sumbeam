import 'dart:math';

import 'match.dart';
import 'types.dart';

/// Money someone sent back, and the purchases it was for. Only made from an answer in the Inbox.
class Payback {
  const Payback({required this.entry, required this.purchases});

  final String entry;
  final List<String> purchases;
}

class Cost {
  Cost(this.minor, {required this.pending});

  int minor;

  /// True while a foreign purchase has no taka cost yet.
  final bool pending;
}

/// What each purchase really cost, in poisha, after charges given back and money sent back.
/// [reversed] holds the charges the person confirmed were given back. Nothing here is assumed.
Map<String, Cost> costs(
  List<Entry> entries, {
  List<Payback> paybacks = const [],
  Set<String> reversed = const {},
  String home = 'BDT',
}) {
  final result = <String, Cost>{};
  for (final e in entries) {
    if (e.kind != Kind.spend && e.kind != Kind.transferOut) continue;
    final minor = e.amount.currency == home ? e.amount.minor : e.taka;
    result[e.id] = Cost(reversed.contains(e.id) ? 0 : (minor ?? 0), pending: minor == null);
  }
  for (final payback in paybacks) {
    final back = entries.where((e) => e.id == payback.entry).firstOrNull;
    if (back == null) continue;
    var left = back.amount.minor;
    for (final id in payback.purchases) {
      final cost = result[id];
      if (cost == null) continue;
      final used = min(left, cost.minor);
      cost.minor -= used;
      left -= used;
    }
  }
  return result;
}
