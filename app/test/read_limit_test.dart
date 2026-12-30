import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/loading/read_limit.dart';
import 'package:sumbeam/money/card_limit.dart';

// Invented amounts. A card row as the server sends it, and its entries as `shown_entries` gives them.
Map<String, Object?> _card({String? kind, int? limit, int? dollar}) => {
  'id': 'c',
  'limit_kind': kind,
  'limit_minor': limit,
  'dollar_limit_minor': dollar,
};

Map<String, Object?> _entry(
  String key,
  String at, {
  String kind = 'spend',
  String? from = 'c',
  String? to,
  int amount = 0,
  String currency = 'BDT',
  int? taka,
  List<Map<String, Object?>>? left,
}) => {
  'key': key,
  'kind': kind,
  'from_account': from,
  'to_account': to,
  'amount_minor': amount,
  'currency': currency,
  'taka_minor': taka,
  'happened_at': '2026-12-${at}T10:00:00Z',
  'card_left': left,
};

Map<String, Object?> _said(int minor, [String currency = 'BDT', bool named = false]) => {
  'account': 'c',
  'minor': minor,
  'currency': currency,
  if (named) 'named': true,
};

void main() {
  test('left is the bank’s latest word, minus later charges and plus later payments', () {
    final limit = readLimit(_card(kind: 'one', limit: 50000000), [
      _entry('a', '01', amount: 100000, left: [_said(38000000)]),
      _entry('b', '02', amount: 50000),
      _entry('c', '03', kind: 'card_payment', from: 'bank', to: 'c', amount: 200000),
      _entry('d', '04', amount: 2000, currency: 'USD', taka: 246000),
    ]);
    expect(limit.takaLeft, 38000000 - 50000 + 200000 - 246000);
    expect(limit.takaLeftOr(999), limit.takaLeft);
  });

  test('without an alert, left is the limit minus what is owed', () {
    final limit = readLimit(_card(kind: 'one', limit: 50000000), [_entry('a', '01', amount: 100000)]);
    expect(limit.takaLeft, isNull);
    expect(limit.takaLeftOr(12000000), 38000000);
  });

  test('two parts each keep their own left, and a move between them leaves one and reaches the other', () {
    final limit = readLimit(_card(kind: 'parts', limit: 38000000, dollar: 100000), [
      _entry('a', '01', amount: 1000, currency: 'USD', left: [_said(91500, 'USD', true)]),
      _entry('b', '02', amount: 300000, left: [_said(31800000, 'BDT', true)]),
      _entry('c', '03', kind: 'transfer', to: 'c', amount: 5000, currency: 'USD', taka: 615000),
    ]);
    expect(limit.takaLeft, 31800000 - 615000);
    expect(limit.dollarLeft, 91500 + 5000);
    expect(limit.isRough, isTrue);
  });

  test('with two parts, a bare amount left isn’t sure, so it isn’t used', () {
    final limit = readLimit(_card(kind: 'parts', limit: 38000000, dollar: 100000), [
      _entry('a', '01', amount: 300000, left: [_said(31800000)]),
    ]);
    expect(limit.takaLeft, isNull);
  });

  test('the alerts’ kind is used until the person chooses, and the person’s choice wins', () {
    final dollarAlert = [
      _entry('a', '01', amount: 2000, currency: 'USD', left: [_said(91500, 'USD', true)]),
    ];
    expect(readLimit(_card(), dollarAlert).kind, LimitKind.parts);
    expect(readLimit(_card(), dollarAlert).isChosen, isFalse);
    expect(readLimit(_card(kind: 'one'), dollarAlert).kind, LimitKind.one);
  });

  test('two alerts days apart that agree make the gap steady, unless a payment is near (CC24)', () {
    final card = _card(kind: 'one', limit: 50000000);
    final steady = readLimit(card, [
      _entry('a', '01', amount: 100000, left: [_said(38000000)]),
      _entry('b', '03', amount: 50000),
      _entry('c', '05', amount: 20000, left: [_said(38000000 - 50000 - 20000)]),
    ]);
    expect(steady.steadySince, DateTime.utc(2026, 12, 1, 10));
    // The bank's amount left means 10,000 more is owed than the app counts: a charge is missing.
    expect(steady.gapWith(12070000 - 1000000), 1000000);
    expect(steady.gapWith(12070000 - 1000000 + 1000000), isNull, reason: 'it adds up');

    final tooClose = readLimit(card, [
      _entry('a', '01', left: [_said(38000000)]),
      _entry('c', '03', left: [_said(38000000)]),
    ]);
    expect(tooClose.steadySince, isNull, reason: 'under 3 days apart');

    final nearPaid = readLimit(card, [
      _entry('a', '01', left: [_said(38000000)]),
      _entry('p', '06', kind: 'card_payment', from: 'bank', to: 'c', amount: 100000),
      _entry('c', '07', left: [_said(38100000)]),
    ]);
    expect(nearPaid.steadySince, isNull, reason: 'the bank may not have booked the payment');

    final disagree = readLimit(card, [
      _entry('a', '01', left: [_said(38000000)]),
      _entry('c', '05', left: [_said(37000000)]),
    ]);
    expect(disagree.steadySince, isNull);
  });
}
