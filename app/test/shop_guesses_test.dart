import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/loading/shop_answers.dart';

/// The first guess for a shop follows what each category means (T15). The names are invented.
void main() {
  test('a shop name gives the category T15 says', () {
    const guesses = {
      'Sample Grocery': 'Household',
      'Sample Mart Gulshan': 'Household',
      'Sample Bazar': 'Household',
      'Sample Super Shop': 'Household',
      'Sample Supermarket': 'Household',
      'Sample Furniture': 'Household',
      'Sample Electronics': null,
      'Smart Sample': null,
      'Sample Fashion House': 'Shopping',
      'Sample Shopping Mall': 'Shopping',
      'Annual Fee': 'Bills',
      'SMS Charge': 'Bills',
      'Excise Duty': 'Bills',
      'Account Maintenance Fee': 'Bills',
      'Sample School Fees': 'Learning',
      'Sample Cafe': 'Food',
    };
    for (final MapEntry(key: shop, value: category) in guesses.entries) {
      expect(guessCategory(shop), category, reason: shop);
    }
  });
}
