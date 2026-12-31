import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/money/card_limit.dart';
import 'package:sumbeam/money/entry.dart';
import 'package:sumbeam/money/taka.dart';

void main() {
  test('taka are written with lakh and crore commas', () {
    expect([0, 999, 1860, 43550, 200000, 1250000, 98765432].map((whole) => showTaka(taka(whole))), [
      '৳0',
      '৳999',
      '৳1,860',
      '৳43,550',
      '৳2,00,000',
      '৳12,50,000',
      '৳9,87,65,432',
    ]);
    expect(showTaka(taka(-200000)), '−৳2,00,000');
    expect(showChange(taka(200000)), '+৳2,00,000');
  });

  test('other currencies keep a comma every three digits', () {
    expect(showDollars(20000000), '\$200,000');
    expect(const Foreign('SAR', 20000050).text, 'SAR 200,000.50');
  });
}
