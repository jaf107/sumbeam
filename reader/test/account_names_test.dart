import 'package:sumbeam_reader/sumbeam_reader.dart';
import 'package:test/test.dart';

void main() {
  test('a first name for a new account comes from who writes about it', () {
    expect(nameFor('alerts@samplebank.com.bd'), 'Samplebank');
    expect(nameFor('no-reply@mail.abc.com', isCard: true), 'ABC card');
    expect(nameFor('SamplePay'), 'SamplePay');
    expect(nameFor(''), 'New account');
    expect(
      nameFor('alerts@samplebank.com.bd', isCard: true, banks: {'samplebank.com.bd': 'Sample Bank'}),
      'Sample Bank card',
    );
  });

  test('the shortest name a bank gives itself wins', () {
    final names = bankNames([
      (sender: 'alerts@samplebank.example', name: 'Sample Bank Mobile App'),
      (sender: 'cards@samplebank.example', name: 'Sample Bank'),
    ]);
    expect(names, {'samplebank.example': 'Sample Bank'});
  });

  test('a made-up account name becomes the bank’s own, but a name the person chose stays', () {
    final better = betterAccountNames(
      [
        (id: 'a', name: 'Samplebank card', firstName: null, tails: ['3333']),
        (id: 'b', name: 'Samplebank', firstName: 'Samplebank', tails: ['1111']),
        (id: 'c', name: 'Sample Bank card', firstName: 'Sample Bank card', tails: ['4444']),
      ],
      {'samplebank.example': 'Sample Bank'},
    );
    // "Sample Bank card" is taken, so the last digits tell them apart.
    expect([for (final b in better) (b.id, b.name)], [('a', 'Sample Bank card 3333')]);
  });

  test('a bank that shouts its name gets usual capitals, and its letters stay', () {
    String called(String name) => bankNames([(sender: 'alerts@samplebank.example', name: name)]).values.single;
    expect(called('SAMPLES CITY BANK'), 'Samples City Bank');
    expect(called('ABC BANK'), 'ABC Bank');
    expect(called('ABC'), 'ABC');
    expect(called('samPay'), 'samPay');
  });

  test('an account already named in capitals gets usual ones, unless the person named it', () {
    final better = betterAccountNames(
      [
        (id: 'a', name: 'SAMPLE BANK card 3333', firstName: null, tails: ['3333']),
        (id: 'b', name: 'SAMPLE BANK', firstName: 'Samplebank', tails: ['1111']),
        (id: 'c', name: 'SAMPLE BANK', firstName: null, tails: []),
      ],
      {'samplebank.example': 'Sample Bank'},
    );
    expect([for (final b in better) (b.id, b.name)], [('a', 'Sample Bank card 3333')]);
  });
}
