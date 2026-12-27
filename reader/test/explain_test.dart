import 'package:sumbeam_reader/sumbeam_reader.dart';
import 'package:test/test.dart';

import 'samples.dart';

const at = '2026-12-10T10:00:00Z';

/// Each piece as "what: words", in the order of the text.
List<String> used(String text) {
  final explained = explain(text, DateTime.parse(at));
  for (final piece in explained.pieces) {
    expect(explained.text.substring(piece.start, piece.end), piece.words);
  }
  return [for (final p in explained.pieces) '${p.what.name}: ${p.words}'];
}

void main() {
  test('a table shows as readable lines, and the values that were used are marked', () {
    final text = cardPurchase(at, 'SAMPLE CAFE', '1,380', '10/12/26, 04:00:00 PM', '98,620.50').text;
    expect(used(text), [
      'kind: transaction was made',
      'shop: SAMPLE CAFE',
      'amount: 1,380',
      'date: 10/12/26, 04:00:00 PM',
      'balance: 98,620.50',
      'card: Card',
      'account: **3333',
    ]);
    final explained = explain(text, DateTime.parse(at));
    expect(explained.text, contains('Merchant Name: SAMPLE CAFE\n'));
    expect(explained.pieces.first.says, Kind.spend);
  });

  test('a sentence broken over lines keeps its places', () {
    expect(
      used('Dear Customer,\n\nYour A/C: 1**1111 has been\n  debited by Tk 500.00 for EFT to A/C: 0**2222.\nThank you'),
      ['account: 1**1111', 'amount: Tk 500.00', 'kind: EFT', 'account: 0**2222'],
    );
  });

  test('Bengali digits and emoji before the words don’t move the places', () {
    expect(used('😀 আপনি ৳ ৫০০ পেমেন্ট করেছেন। Balance Tk 1,500.00'), contains('amount: ৳ 500'));
  });

  test('the footer is shown but never marked', () {
    const text = 'You spent BDT 250.00 at SAMPLE SHOP. Card ***3333\n\nBest Regards,\nCall 16000 on 10/12/2026';
    final explained = explain(text, DateTime.parse(at));
    expect(explained.text, contains('Best Regards'));
    expect(used(text), ['kind: spent', 'amount: BDT 250.00', 'shop: SAMPLE SHOP', 'card: Card', 'account: ***3333']);
  });

  test('a message without a payment marks nothing', () => expect(used('See you at 5'), isEmpty));
}
