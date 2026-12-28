import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/accounts/known_names.dart';
import 'package:sumbeam/money/account.dart';

void main() {
  test('with nothing typed, the most used come first', () {
    expect(knownNames(AccountKind.mobileWallet, ''), ['bKash', 'Nagad', 'Rocket', 'Upay']);
    expect(knownNames(AccountKind.cash, ''), isEmpty);
  });

  test('any typed word finds a bank, and a short name does too', () {
    expect(knownNames(AccountKind.card, 'BRAC Visa Signature Bank').first, 'BRAC Bank');
    expect(knownNames(AccountKind.bank, 'dbbl'), ['Dutch-Bangla Bank']);
    expect(knownNames(AccountKind.bank, 'bangla').first, 'Dutch-Bangla Bank');
    expect(knownNames(AccountKind.bank, 'bank'), knownNames(AccountKind.bank, ''), reason: 'every bank has that word');
  });

  test('the best fit comes first', () {
    expect(knownNames(AccountKind.bank, 'islami bank bangladesh').first, 'Islami Bank Bangladesh');
  });

  test('each kind has its own list', () {
    expect(knownNames(AccountKind.bank, 'bkash'), isEmpty);
    expect(knownNames(AccountKind.card, 'lanka'), ['LankaBangla Finance']);
    expect(knownNames(AccountKind.bank, 'lanka'), isEmpty);
  });

  test('what was typed besides the bank is the card', () {
    expect(wordsBesides('BRAC Visa Signature Bank', 'BRAC Bank'), 'Visa Signature');
    expect(wordsBesides('ebl platinum', 'Eastern Bank'), 'platinum');
    expect(wordsBesides('City Bank', 'City Bank'), '');
  });
}
