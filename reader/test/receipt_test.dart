import 'dart:convert';

import 'package:sumbeam_reader/sumbeam_reader.dart';
import 'package:test/test.dart';

import 'samples.dart';

final arrived = DateTime.parse('2026-12-10T11:44:00Z');

/// A ride with the layout of a real receipt. Everything in it is invented.
String ride(String payments) =>
    '| Thanks for riding, Sample Person |\n| Total | BDT 310.50 |\n| Trip fare | BDT 280.50 |\n| Booking Fee | BDT 30.00 |\n'
    '| Payments |\n$payments\n| 12/10/26 5:43 PM |\n| 1 Sample Road, Sample Town |\n| You rode with SAMPLE DRIVER |';

Reading? paidInCash(String text) => switch (read(text, arrived)) {
  Understood(:final reading) when reading.isCash => reading,
  _ => null,
};

void main() {
  test('a ride paid in cash is spending that a person checks', () {
    final r = paidInCash(ride('| Cash | BDT 310.50 |'))!;
    expect(
      (r.kind, r.amount, r.printedAt),
      (Kind.spend, const Money(31050, 'BDT'), DateTime.utc(2026, 12, 10, 11, 43)),
    );
    expect(r.doubts, isNotEmpty);
  });

  test('any shop can say it in its own words', () {
    for (final text in [
      'Sample Grocery\nGrand Total: Tk 1,250\nPayment method: Cash',
      'Sample Grocery\nTotal\n৳1,250.00\nCash\n৳1,250.00',
      'Order total: 1250 BDT\nPaid by cash',
      'Subtotal: Tk 1,300\nDiscount: Tk 50\nTotal: Tk 1,250\nCash Tendered: Tk 1,500\nChange: Tk 250',
      'You paid Tk 1,250 in cash. Thank you for shopping.',
    ]) {
      expect(paidInCash(text)?.amount, const Money(125000, 'BDT'), reason: text);
    }
  });

  test('a shop’s phone number doesn’t make it a bank message', () {
    final text = maskLongNumbers('Sample Grocery\nHelpline: 09600000000\nTotal: Tk 1,250\nCash: Tk 1,250');
    expect(text, contains('*******0000'));
    expect(paidInCash(text)?.amount.minor, 125000);
  });

  test('only the part paid in cash counts', () {
    expect(paidInCash(ride('| Uber Cash | BDT 200.00 |\n| Cash | BDT 110.50 |'))?.amount.minor, 11050);
  });

  test('a receipt paid any other way stays out, because the bank writes about it', () {
    for (final text in [
      ride('| Visa ••••3333 | BDT 310.50 |'),
      ride('| Uber Cash | BDT 310.50 |'),
      ride('| Visa ••••3333 | BDT 310.50 |\n| Cash | BDT 0.00 |'),
      'Total: Tk 500\nPayment method: Cash on delivery',
      'Total: Tk 500\nPayment: Cashback',
      'Total: Tk 500\nPaid by cash\nYour order was cancelled.',
      'Get Tk 100 cashback when you spend Tk 1,000',
      'Total: Tk 500. Cash or card accepted.',
    ]) {
      expect(isWorthSaving(text, read(text, arrived)), isFalse, reason: text);
    }
  });

  test('a bank message about cash is read as before', () {
    final r =
        (read('BDT 5,000.00 cash withdrawn from A/C ***1111 at ATM. Cash: BDT 5,000', arrived) as Understood).reading;
    expect((r.kind, r.isCash, r.fromTail), (Kind.cashWithdrawal, false, '1111'));
  });

  test('only the lines about money are kept, and they read the same', () {
    final whole = ride('| Cash | BDT 310.50 |');
    final result = read(whole, arrived);
    final kept = partToKeep(whole, result);
    expect(kept, 'Total: BDT 310.50\nCash: BDT 310.50\n12/10/26 5:43 PM');
    expect(jsonEncode(read(kept, arrived)), jsonEncode(result));
    expect(
      [for (final p in explain(kept, arrived).pieces) (p.what, p.words)],
      [(PieceKind.amount, 'BDT 310.50'), (PieceKind.kind, 'Cash')],
    );
  });

  test('it leaves Cash and never joins a card payment of the same amount', () {
    const wallet = Account(id: 'cash', name: 'Cash', type: 'cash');
    final r = match(
      [
        message('receipts@rides.example', '2026-12-08T10:07:00Z', ride('| Cash | BDT 310.50 |')),
        cardPurchase('2026-12-08T10:08:00Z', 'SAMPLE SHOP', '310.50', '08/12/26, 04:08:00 PM', '95,000'),
      ],
      [...accounts, wallet],
    );
    expect([for (final e in r.entries) e.from], ['cash', isNot('cash')]);
    expect(r.questions.single, isA<CheckReading>());
  });

  test('a receipt in Bangla, with Bangla digits and the currency on either side, is found', () {
    for (final text in [
      'নমুনা দোকান\nমোট: ৳১,২৫০\nনগদ: ৳১,৫০০',
      'নমুনা দোকান\nসর্বমোট ১২৫০ টাকা\nপরিশোধ: নগদ',
      'Sample Grocery\nমোট টাকা: ১,২৫০.০০ টাকা\nনগদে পরিশোধিত',
      'Sample Grocery\nTotal: 1,250 Tk\nPayment method: ক্যাশ',
      'Sample Grocery\nGrand Total: BDT1,250\nPaid by cash',
    ]) {
      expect(paidInCash(text)?.amount, const Money(125000, 'BDT'), reason: text);
    }
  });

  test('a receipt without a currency is asked about, not guessed', () {
    final r = paidInCash('Sample Grocery\nTotal: 1,250\nPayment method: Cash')!;
    expect(r.amount, const Money(125000, 'BDT'));
    expect(r.doubts, contains('No currency was stated.'));
  });

  test('a message from the Nagad wallet, whose name is the word for cash, is no cash receipt', () {
    const text =
        'নগদ: আপনার অ্যাকাউন্ট থেকে ৫০০.০০ টাকা SAMPLE SHOP এ পেমেন্ট সফল হয়েছে। ব্যালেন্স ১,০০০.০০ টাকা। TxnID AB12CD34';
    expect(paidInCash(text), isNull);
    expect(paidInCash('ক্যাশ ইন ১,০০০.০০ টাকা সফল হয়েছে। ব্যালেন্স ২,২০০.০০ টাকা।'), isNull);
  });

  test('a ride paid to the driver by Send Money is one entry from the wallet, not cash', () {
    const wallet = Account(id: 'cash', name: 'Cash', type: 'cash');
    final receipt = message('receipts@rides.example', '2026-12-10T11:50:00Z', ride('| Cash | BDT 310.50 |'));
    final paid = sendMoney('2026-12-10T11:44:00Z', '310.50', '1,689.50', '10/12/2026 17:44');
    final r = match([receipt, paid], [...accounts, wallet]);
    final e = r.entries.single;
    expect((e.from, e.kind), ('wallet', Kind.spend));
    expect(e.messages, [paid.id, receipt.id]);
    expect(r.questions, isEmpty);

    // Two payments could be it, so the receipt stays apart and is asked about.
    final other = sendMoney('2026-12-10T12:30:00Z', '310.50', '1,379.00', '10/12/2026 18:30', 'BB12CD34EF');
    final unsure = match([receipt, paid, other], [...accounts, wallet]);
    expect([for (final e in unsure.entries) e.from], containsAll(['cash', 'wallet']));
    expect(unsure.questions.whereType<CheckReading>(), isNotEmpty);
  });

  test('a ride is cash only when its receipt names cash alone', () {
    expect(paidInCash(ride('| Payments |\n| Cash | BDT 310.50 |'))?.amount.minor, 31050);
    expect(paidInCash(ride('Payment method: Cash'))?.amount.minor, 31050);
    for (final payments in [
      '',
      'Payment: Cash or bKash',
      'Payment method: Cash/bKash',
      'Pay the driver in cash or by bKash.',
      'পরিশোধ: নগদ বা বিকাশ',
    ]) {
      expect(paidInCash(ride(payments)), isNull, reason: payments);
    }
  });
}
