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
}
