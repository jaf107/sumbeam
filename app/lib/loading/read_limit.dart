import 'package:sumbeam_reader/sumbeam_reader.dart' show guessedLimitKind;

import '../money/card_limit.dart';
import 'rows.dart';

LimitKind? _kind(String? code) => switch (code) {
  'one' => LimitKind.one,
  'parts' => LimitKind.parts,
  _ => null,
};

/// A card's limit as the person saved it, the kind its alerts show, and what its bank says is left (CC19, CC21).
/// [entries] are those on the card, as `shown_entries` gives them.
CardLimit readLimit(Row card, List<Row> entries) {
  final id = card.text('id');
  final chosen = _kind(card.textOrNull('limit_kind'));
  final kind = chosen ?? _kind(guessedLimitKind(entries, id));
  final sorted = [...entries]..sort((a, b) => _at(a).compareTo(_at(b)));
  return CardLimit(
    kind: kind,
    isChosen: chosen != null,
    taka: card.amount('limit_minor'),
    dollar: kind == LimitKind.parts ? card.amount('dollar_limit_minor') : null,
    takaLeft: _left(id, kind, 'BDT', sorted),
    dollarLeft: kind == LimitKind.parts ? _left(id, kind, 'USD', sorted) : null,
    steadySince: kind == LimitKind.one ? _steadySince(id, sorted) : null,
  );
}

const _apart = Duration(days: 3);

/// When an older alert said the same as the newest, once both are counted forward to now (CC24). Then a gap between
/// the limit and what is owed is no timing: a charge or payment is missing. An alert near a payment or refund to the
/// card doesn't count, since the bank may not have booked it yet.
DateTime? _steadySince(String card, List<Row> sorted) {
  final paid = [
    for (final e in sorted)
      if (e['to_account'] == card) _at(e),
  ];
  bool isNearPaid(DateTime at) => paid.any((p) => p.difference(at).abs() < _apart);
  // Each alert's amount left minus every change up to it. Two alerts that agree have the same.
  final said = <(DateTime, int)>[];
  var changed = 0;
  for (final e in sorted) {
    changed += _change(card, LimitKind.one, 'BDT', e);
    for (final one in [...?(e['card_left'] as List?)].cast<Row>()) {
      if (one['account'] == card && one['currency'] == 'BDT') said.add((_at(e), one.amount('minor')! - changed));
    }
  }
  if (said.isEmpty || isNearPaid(said.last.$1)) return null;
  final (newest, value) = said.last;
  return said.where((s) => s.$2 == value && newest.difference(s.$1) >= _apart && !isNearPaid(s.$1)).firstOrNull?.$1;
}

/// The newest amount left that surely is this part's, plus what every later entry did to that part. With one limit,
/// every amount left in taka is sure; with two parts, or while the kind isn't known, only one that names its currency.
int? _left(String card, LimitKind? kind, String currency, List<Row> sorted) {
  int? left;
  for (final e in sorted) {
    if (left != null) left += _change(card, kind, currency, e);
    for (final said in [...?(e['card_left'] as List?)].cast<Row>()) {
      final isSure = kind == LimitKind.one || said['named'] == true;
      if (said['account'] == card && said['currency'] == currency && isSure) left = said.amount('minor');
    }
  }
  return left;
}

/// What [e] did to the [currency] part of [card]: a charge lowers what is left, a payment or refund raises it.
int _change(String card, LimitKind? kind, String currency, Row e) {
  final isFrom = e['from_account'] == card, isTo = e['to_account'] == card;
  final amount = e.amount('amount_minor') ?? 0;
  final taka = e.amount('taka_minor') ?? (e['currency'] == 'BDT' ? amount : 0);
  final sign = (isTo ? 1 : 0) - (isFrom ? 1 : 0);
  if (kind != LimitKind.parts) return currency == 'BDT' ? sign * taka : 0;
  // Taka moved into the dollar part leaves one part and reaches the other (CC20).
  if (isFrom && isTo) return currency == 'BDT' ? -taka : (e['currency'] == currency ? amount : 0);
  return e['currency'] == currency ? sign * amount : 0;
}

DateTime _at(Row e) => DateTime.parse(e.text('happened_at'));
