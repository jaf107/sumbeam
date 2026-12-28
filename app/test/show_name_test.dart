import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/money/entry.dart';

void main() {
  test('shop names show in Title Case, but abbreviations and mixed names stay', () {
    expect(showName('BLUE BIRD - CAFE'), 'Blue Bird - Cafe');
    expect(showName('green leaf store'), 'Green Leaf Store');
    expect(showName('CSD SHOP MIRPUR'), 'CSD Shop Mirpur');
    expect(showName('KFC'), 'KFC');
    expect(showName('MY TEA STALL'), 'My Tea Stall');
    expect(showName("SAM'S 7-ELEVEN"), "Sam's 7-Eleven");
    expect(showName('Rupa traders'), 'Rupa traders');
    expect(showName('iFarm Shop'), 'iFarm Shop');
  });
}
