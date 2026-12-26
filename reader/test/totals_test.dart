import 'package:sumbeam_reader/sumbeam_reader.dart';
import 'package:test/test.dart';

import 'samples.dart';

final dinner = cardPurchase('2026-12-12T11:18:32Z', 'SAMPLE GRILL', '900', '12/12/26, 05:18:30 PM', '99,100');

Message back(String amount, String note, [String day = '12']) => alert(
  '2026-12-${day}T12:25:48Z',
  'TRANSFER',
  amount,
  'Credit',
  '$day/12/2026',
  'APP : $note;10000009 / TrnUniqueId:AB202612120000000000',
);

void main() {
  test('a friend paying back a share is asked about, then lowers that purchase', () {
    final r = match([dinner, back('450.00', 'grill')], accounts);
    final [purchase, returned] = r.entries;
    final question = r.questions.single as PossiblePayback;
    expect(question.entry, returned.id);
    expect(question.purchases, [purchase.id]);
    expect(costs(r.entries)[purchase.id]!.minor, 90000);

    final answer = Payback(entry: returned.id, purchases: [purchase.id]);
    expect(costs(r.entries, paybacks: [answer])[purchase.id]!.minor, 45000);
  });

  test('money back larger than the purchase, too late or unrelated is not a payback', () {
    for (final m in [back('5,000.00', 'grill'), back('450.00', 'grill', '22'), back('450.00', 'rent')]) {
      expect(match([dinner, m], accounts).questions, isEmpty);
    }
  });

  test('money back never makes a purchase cost less than nothing', () {
    final [purchase, returned] = match([dinner, back('900.00', 'grill')], accounts).entries;
    final answer = Payback(entry: returned.id, purchases: [purchase.id]);
    expect(costs([purchase, returned], paybacks: [answer, answer])[purchase.id]!.minor, 0);
  });

  test('a charge the person says was given back costs nothing', () {
    final entries = match([dinner], accounts).entries;
    expect(costs(entries, reversed: {entries.single.id})[entries.single.id]!.minor, 0);
  });
}
