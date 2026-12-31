import 'package:sumbeam_reader/sumbeam_reader.dart';
import 'package:test/test.dart';

import 'samples.dart';

final rows = [for (final a in accounts) AccountRow(a)];

/// One card purchase a day at each shop, oldest first.
Ledger read(List<String> shops, {Map<String, String> categories = const {}, Map<String, String?> answers = const {}}) =>
    ledger(
      [
        for (final (i, shop) in shops.indexed)
          cardPurchase('2026-12-${10 + i}T10:00:00Z', shop, '100', '${10 + i}/12/26, 04:00:00 PM', '${90 - i},000'),
      ],
      rows,
      shops: categories,
      shopAnswers: answers,
    );

List<Map<String, Object?>> asked(Ledger l) => [
  for (final q in l.questions)
    if (q['type'] == 'same_shop') q,
];

List<Object?> parties(Ledger l) => [for (final e in l.entries) e['party']];

void main() {
  test('branches of one name are one question, and "Same shop" gives them the shared part', () {
    final shops = ['SAMPLE CAFE GULSHAN', 'SAMPLE CAFE BANANI', 'SAMPLE CAFE 12', 'SAMPLE CAFE GULSHAN'];
    final q = asked(read(shops)).single;
    expect(q['key'], 'same_shop:SAMPLE CAFE 12|SAMPLE CAFE BANANI|SAMPLE CAFE GULSHAN');
    final detail = q['detail']! as Map<String, Object?>;
    expect(detail['keep'], 'SAMPLE CAFE');
    expect((detail['names']! as List).first, {
      'name': 'SAMPLE CAFE GULSHAN',
      'payments': 2,
      'last': '2026-12-13T10:00:00.000Z',
    });

    final joined = read([...shops, 'SAMPLE CAFE UTTARA'], answers: {q['key']! as String: 'SAMPLE CAFE'});
    expect(parties(joined).toSet(), {'SAMPLE CAFE'}, reason: 'a branch seen later joins as C31 already does');
    expect(asked(joined), isEmpty);
  });

  test('"Different shops" is never asked again and stops the join without a question', () {
    const key = 'same_shop:SAMPLE CAFE BANANI|SAMPLE CAFE GULSHAN';
    final apart = read(['SAMPLE CAFE GULSHAN', 'SAMPLE CAFE BANANI', 'SAMPLE CAFE'], answers: {key: null});
    expect(asked(apart), isEmpty);
    expect(parties(apart), ['SAMPLE CAFE GULSHAN', 'SAMPLE CAFE BANANI', 'SAMPLE CAFE']);
  });

  test('a one-word brand with places is asked about, but never joined without a question', () {
    final l = read(['SAMPLO GULSHAN', 'SAMPLO BANANI']);
    expect(parties(l), ['SAMPLO GULSHAN', 'SAMPLO BANANI']);
    expect((asked(l).single['detail']! as Map)['keep'], 'SAMPLO');
  });

  test('names one letter apart, or with two letters swapped, are asked about in pairs', () {
    for (final other in ['SAMPEL BAKERY', 'SAMPL BAKERY', 'SAMPLEE BAKERY', 'SAMPLA BAKERY']) {
      final q = asked(read(['SAMPLE BAKERY', 'SAMPLE BAKERY', other])).single;
      expect((q['detail']! as Map)['keep'], 'SAMPLE BAKERY', reason: 'more payments: $other');
    }
    final once = read(['SAMPEL BAKERY', 'SAMPLE BAKERY'], categories: {'SAMPLE BAKERY': 'food'});
    expect((asked(once).single['detail']! as Map)['keep'], 'SAMPLE BAKERY', reason: 'the name with a category');
    final tie = read(['SAMPEL BAKERY', 'SAMPLE BAKERY']);
    expect((asked(tie).single['detail']! as Map)['keep'], 'SAMPEL BAKERY', reason: 'the name seen first');

    final joined = read(
      ['SAMPEL BAKERY', 'SAMPLE BAKERY'],
      answers: {asked(tie).single['key']! as String: 'SAMPLE BAKERY'},
    );
    expect(parties(joined), ['SAMPLE BAKERY', 'SAMPLE BAKERY']);
  });

  test('when unsure it never asks: short words, digits, business words, two changes or two categories', () {
    expect(asked(read(['ABCD CAFE', 'ABCE CAFE'])), isEmpty, reason: 'a word under 5 letters');
    expect(asked(read(['SAMPLE MART PHARMACY', 'SAMPLE MART PHARMACI'])), isEmpty, reason: 'a business word');
    expect(asked(read(['SAMPLE DAIRY', 'SAMPLE BAKERY'])), isEmpty, reason: 'business words are not places');
    expect(asked(read(['SAMPLE MARKET', 'SAMPLE MARKUP'])), isEmpty, reason: 'a business word on one side');
    expect(asked(read(['SAMPLE BAKERY', 'SMAPEL BAKERY'])), isEmpty, reason: 'two changes');
    expect(
      asked(
        read(
          ['SAMPLE CAFE GULSHAN', 'SAMPLE CAFE BANANI'],
          categories: {'SAMPLE CAFE GULSHAN': 'food', 'SAMPLE CAFE BANANI': 'household'},
        ),
      ),
      isEmpty,
      reason: 'two categories',
    );
  });
}
