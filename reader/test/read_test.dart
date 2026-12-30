import 'dart:convert';

import 'package:sumbeam_reader/sumbeam_reader.dart';
import 'package:test/test.dart';

import 'samples.dart';

const at = '2026-12-10T10:00:00Z';
final arrived = DateTime.parse(at);

Reading ok(String text) => (read(text, arrived) as Understood).reading;

String skipped(String text) => switch (read(text, arrived)) {
  Ignored(:final why) => why,
  Unclear() => 'unclear',
  Understood() => 'read',
  Bill() => 'bill',
};

void main() {
  test('amounts keep every poisha and accept lakh commas', () {
    expect(toMinor('1,52,215.52'), 15221552);
    expect(toMinor('1,00000.00'), 10000000);
    expect(toMinor('430.4'), 43040);
    expect(toMinor('80'), 8000);
  });

  test('the date order closest to the arrival time wins', () {
    final shortlyAfter = DateTime.parse('2026-12-03T10:08:55Z');
    final printed = DateTime.parse('2026-12-03T10:08:53Z');
    expect(findDate('on 03/12/26, 04:08:53 PM', shortlyAfter), printed);
    expect(findDate('12/3/2026 4:08:53 PM', shortlyAfter), printed);
    expect(findDate('26-12-03 16:08:53', shortlyAfter), printed);
    expect(
      findDate('20-Dec-26 12:11:49 AM', DateTime.parse('2026-12-19T18:12:00Z')),
      DateTime.parse('2026-12-19T18:11:49Z'),
    );
  });

  test('card purchase in a table', () {
    final r = ok(cardPurchase(at, 'SAMPLE CAFE', '1,380', '10/12/26, 04:00:00 PM', '98,620.50').text);
    expect(r.kind, Kind.spend);
    expect(r.amount.minor, 138000);
    expect(r.balance?.minor, 9862050);
    expect(r.fromTail, '3333');
    expect(r.party, 'SAMPLE CAFE');
  });

  test('foreign purchase keeps its currency while the balance stays in taka', () {
    final r = ok(cardPurchase(at, 'SOFTWARE CO', '20', '10/12/26, 04:00:00 PM', '98,620.50', 'USD').text);
    expect(r.amount, Money(2000, 'USD'));
    expect(r.balance, Money(9862050, 'BDT'));
  });

  test('a card bill payment is never spending', () {
    expect(ok(cardPaid(at, '4,000', '2026-12-10 04:00:00 PM', '99,000').text).kind, Kind.cardPayment);
    final out = ok(bankToCard(at, '4,000.00', '60,000.00').text);
    expect(out.kind, Kind.cardPayment);
    expect(out.direction, Direction.moneyOut);
    expect((out.fromTail, out.toTail), ('1111', '3333'));
    final foreign = ok(
      'CARDS: Payment of USD430.40 credited to Card 500000**4444 on 10-Dec-26 03:11:49 PM. Thank You.',
    );
    expect(foreign.kind, Kind.cardPayment);
  });

  test('a bill payment has no shop, and remarks name the person money was sent to', () {
    expect(ok(cardPaid(at, '4,000', '2026-12-10 04:00:00 PM', '99,000').text).party, isNull);
    const remarks =
        "APP Trans, From A/C NO. **********2222 TO: A/C:*********5555, SAMPLE PERSON, BANK D LTD, BRANCH, lunch";
    final text = alert(at, 'TRANSFER', '44.00', 'Debit', '10/12/2026', remarks).text;
    expect(ok(text).party, 'SAMPLE PERSON');
    expect(ok(text).note, contains('lunch'));
    final used = explain(text, DateTime.parse(at)).pieces.where((p) => p.what == PieceKind.shop);
    expect(used.single.words, 'SAMPLE PERSON');
  });

  test('the shop as the bank wrote it stays in the explanation', () {
    final text = cardPurchase(at, 'SAMPLE CAFE DHAKA BD', '1,380', '10/12/26, 04:00:00 PM', '98,620.50').text;
    expect(ok(text).party, 'SAMPLE CAFE');
    final used = explain(text, DateTime.parse(at)).pieces.where((p) => p.what == PieceKind.shop);
    expect(used.single.words, 'SAMPLE CAFE DHAKA BD');
  });

  test('security words in a footer do not hide a real transaction, but login codes are dropped', () {
    expect(ok(appTransfer(at, '44', '26-12-10 16:00:00', '9000000000001', '10000001').text).kind, Kind.transferOut);
    expect(skipped('Use OTP: 123456 for transaction of BDT 506.18 at shop using Card#**3333.'), 'code');
    expect(skipped('Your One-Time Password (OTP) is 123456. Never share OTP, PIN or CVV.'), 'code');
    expect(skipped('Your OTP for payment of Tk 500.00 to SAMPLE SHOP from card ***3333 is 123456'), 'code');
    expect(skipped('OTP for Tk 1,250 at SAMPLE SHOP, A/C ***1111: 4821'), 'code');
    expect(skipped('123456 is the OTP for your payment of BDT 900 from card ***3333.'), 'code');
    expect(skipped('Use 123456 as OTP to pay Tk 900. Balance Tk 1,000.00'), 'code');
    expect(skipped('আপনার ওটিপি ১২৩৪৫৬। পেমেন্ট Tk ৫০০'), 'code');
    const warning = 'Do not share your OTP or PIN.';
    expect(
      ok('Payment Tk 500.00 to SAMPLE SHOP successful. $warning Balance Tk 5000.00. TrxID AAA1BBB2CC').amount.minor,
      50000,
    );
    expect(
      ok('Payment Tk 500.00 to SAMPLE SHOP successful. Never share OTP, balance is 5000.00 Tk').amount.minor,
      50000,
    );
  });

  test('declines, bills, offers, forms and messages without money are ignored', () {
    expect(skipped('Transaction declined for credit card ***3333. Limit of USD 300 exceeded.'), 'declined');
    expect(skipped('Credit card 00000000, Dec 26 bill - Total BDT 5,000. Minimum due BDT 500.'), 'bill');
    expect(skipped('Get up to Tk 500 cashback this weekend!'), 'promotion');
    expect(
      skipped(
        'Thanks for filling out Sample Reinvestment\nHere’s what was received.\n'
        'Current balance: BDT 150,000\nSample Farm price per unit: BDT 300,000\nReturn: 9.25%',
      ),
      'form',
    );
    expect(skipped('Payment received for your order. Sample Farm price per unit: BDT 300,000.'), 'no_account');
    expect(
      skipped('Your request for Payment Update has been placed as per sl no: 202600000000. Help line: 00000'),
      'no_amount',
    );
  });

  test('an "ATM Cash" label is a withdrawal only when money leaves', () {
    Kind kind(String side, String remarks) =>
        ok(alert(at, 'ATM Cash', '1,000.00', side, '10/12/2026', remarks).text).kind;
    expect(kind('Credit', 'NPSB IBFT / 12345'), Kind.transferIn);
    expect(kind('Debit', 'SAMPLE ATM'), Kind.cashWithdrawal);
  });

  test('paying a shop by QR is spending even when the bank calls it a transfer', () {
    const remarks = 'APP Trans, BQR TO: A/C:9000000000000000001 , SAMPLE PHARMACY, 10000001';
    final r = ok(alert(at, 'TRANSFER', '460.00', 'Debit', '10/12/2026', remarks).text);
    expect(r.kind, Kind.spend);
    expect(r.note, contains('SAMPLE PHARMACY'));
    expect(r.note, isNot(matches(RegExp(r'\d{5}'))));
  });

  test('wallet SMS', () {
    final pay = ok(
      'Payment of Tk 30.00 to Sample Charity-1-RM00000 is successful. Balance Tk 303.27. TrxID AAA1BBB2CC at 10/12/2026 16:00',
    );
    expect((pay.kind, pay.amount.minor, pay.balance?.minor, pay.ref), (Kind.spend, 3000, 30327, 'AAA1BBB2CC'));
    final got = ok(
      'You have received Tk 1,495.00 from 01700000000. Fee Tk 0.00. Balance Tk 1,514.32. TrxID AAA1BBB2CD at 10/12/2026 14:56',
    );
    expect((got.kind, got.direction, got.amount.minor), (Kind.moneyIn, Direction.moneyIn, 149500));
    expect(got.fee, isNull);
  });

  test('a layout never seen before still reads', () {
    final r = ok('Dear Sir, you spent ৳২,৫০০ at Notun Dokan on 10-12-2026. A/C XX9876 bal ৳১০,০০০');
    expect((r.kind, r.amount.minor, r.balance?.minor, r.fromTail), (Kind.spend, 250000, 1000000, '9876'));
  });

  test('money with no direction is reported as unclear, not guessed', () {
    expect(skipped('Notice regarding Tk 500 on A/C XX9876.'), 'unclear');
  });

  test('a shop receipt with no account number is not saved', () {
    bool saved(String text) => isWorthSaving(text, read(text, arrived));
    expect(saved('Thanks for your order! Total paid: Tk 450. Your payment was received.'), isFalse);
    expect(saved(bankToCard(at, '4,000.00', '60,000.00').text), isTrue);
    expect(saved('Notice regarding Tk 500 on A/C XX9876.'), isTrue);
  });

  test('a saved reading comes back exactly the same', () {
    final texts = [
      cardPurchase(at, 'SAMPLE CAFE', '20', '10/12/26, 04:00:00 PM', '98,620.50', 'USD').text,
      appTransfer(at, '44', '26-12-10 16:00:00', '9000000000001', '10000001').text,
      'Payment of Tk 30.00 to Sample Charity is successful. Fee Tk 5.00. TrxID AAA1BBB2CC at 10/12/2026 16:00',
      'Your OTP is 123456.',
      'Notice regarding Tk 500 on A/C XX9876.',
    ];
    for (final text in texts) {
      final json = jsonEncode(read(text, arrived));
      expect(jsonEncode(ReadResult.fromJson(jsonDecode(json) as Map<String, Object?>)), json);
    }
  });

  test('a card is told apart from the bank account that pays its bill, and from a debit card', () {
    expect(ok('BDT 500.00 spent at SAMPLE SHOP with card ***3333').isCard, isTrue);
    expect(ok('Tk 500.00 debited from A/C ***1111 for payment to credit card ***3333').isCard, isFalse);
    expect(ok('Tk 500.00 debited. From Account/Card Number ***1111').isCard, isFalse);
    expect(ok('BDT 500.00 spent at SAMPLE SHOP with debit card ***1111').isCard, isFalse);
  });

  test('a number too long to be money is never an amount', () {
    expect(skipped('BDT 99999999999999999999999 debited from card ***1234'), 'no_amount');
  });

  test('a charge of zero is not an entry, but a second amount beside it is asked about', () {
    expect(skipped('BDT 0.00 debited from card ***1234'), 'no_amount');
    expect(skipped('BDT 0.00 debited from card ***1234 and BDT 500.00 paid'), 'unclear');
  });

  group('a card bill', () {
    Bill bill(String text) => read(text, arrived) as Bill;

    test('keeps the card, the total, the minimum and the due date', () {
      final b = bill(
        'Dear Customer, the statement of your Credit Card ending 4321 is ready.\n'
        'Total Amount Due: BDT 12,345.67\nMinimum Amount Due: BDT 617.28\nPayment Due Date: 05 Jan 2027',
      );
      expect(b.cardTail, '4321');
      expect(b.total, const Money(1234567, 'BDT'));
      expect(b.minimum, const Money(61728, 'BDT'));
      expect(b.dueOn, DateTime.utc(2027, 1, 5));
      expect(b.billedOn, DateTime.utc(2026, 12, 10));
    });

    test('reads a bill in one sentence, and a dollar bill in dollars', () {
      final b = bill('Card 1234-56XX-XXXX-9876 bill - Total USD 210.50, Minimum due USD 25.00. Pay by 28/12/2026.');
      expect(
        (b.cardTail, b.total, b.minimum, b.dueOn),
        ('9876', const Money(21050, 'USD'), const Money(2500, 'USD'), DateTime.utc(2026, 12, 28)),
      );
    });

    test('a bill without a due date keeps the rest', () {
      final b = bill('Your credit card **5555 statement: Statement balance Tk 3,000.00. Minimum due Tk 500.00.');
      expect((b.total, b.dueOn), (const Money(300000, 'BDT'), null));
    });

    test('a bill that names no card or no total is skipped, and the person types it', () {
      expect(skipped('Your e-statement for December is attached. Minimum due BDT 500.'), 'bill');
      expect(read('Your e-statement for December is attached. Minimum due BDT 500.', arrived), isA<Ignored>());
      expect(
        read('Credit card ending 4321: your statement is attached. Minimum due BDT 500.', arrived),
        isA<Ignored>(),
      );
    });

    test('reads the text of a statement PDF, with the card in four groups and more dates after the due date', () {
      final b = bill(
        'SAMPLE BANK CREDIT CARD STATEMENT\nCard Number: 4111 XXXX XXXX 1234\nTotal Amount Due BDT 18,450.00\n'
        'Minimum Amount Due BDT 920.00\nPayment Due Date: 22 Jan 2027\n05 Dec 2026 PAYMENT RECEIVED 10,000.00 CR',
      );
      expect((b.cardTail, b.total.minor, b.dueOn), ('1234', 1845000, DateTime.utc(2027, 1, 22)));
    });

    test('is saved, and comes back the same from JSON', () {
      const text = 'Credit Card ending 4321. Total Amount Due: BDT 1,000.00. Payment Due Date: 05 Jan 2027';
      final b = bill(text);
      expect(isWorthSaving(text, b), isTrue);
      expect(ReadResult.fromJson(b.toJson()).toJson(), b.toJson());
    });
  });

  group('Bangla messages from a bank or a wallet', () {
    test('sending money from a wallet is a transfer out, with its fee, balance and TrxID', () {
      final r = ok(
        'সেন্ড মানি ৫০০.০০ টাকা ০১৭০০০০০০০০ নম্বরে সফল হয়েছে। ফি ৫.০০ টাকা। ব্যালেন্স ১,২০০.০০ টাকা। '
        'TrxID AAA1BBB2CC ১০/১২/২০২৬ ১৬:০০',
      );
      expect(
        (r.kind, r.direction, r.amount, r.fee, r.balance, r.ref),
        (
          Kind.transferOut,
          Direction.moneyOut,
          const Money(50000, 'BDT'),
          const Money(500, 'BDT'),
          const Money(120000, 'BDT'),
          'AAA1BBB2CC',
        ),
      );
    });

    test('cash in to a wallet is money in, and cash out is a withdrawal', () {
      final cashIn = ok('ক্যাশ ইন ১,০০০.০০ টাকা সফল হয়েছে। ব্যালেন্স ২,২০০.০০ টাকা। TrxID AAA1BBB2CD');
      expect((cashIn.direction, cashIn.amount), (Direction.moneyIn, const Money(100000, 'BDT')));
      final cashOut = ok('ক্যাশ আউট ২,০০০.০০ টাকা সফল হয়েছে। ফি ৩৭.০০ টাকা। ব্যালেন্স ২০০.০০ টাকা। TrxID AAA1BBB2CE');
      expect((cashOut.kind, cashOut.amount), (Kind.cashWithdrawal, const Money(200000, 'BDT')));
    });

    test('a payment names the shop', () {
      final r = ok('পেমেন্ট ৩০০.০০ টাকা SAMPLE SHOP এ সফল হয়েছে। ব্যালেন্স ৯০০.০০ টাকা। TrxID AAA1BBB2CF');
      expect((r.kind, r.amount, r.party), (Kind.spend, const Money(30000, 'BDT'), 'SAMPLE SHOP'));
    });

    test('a bank names the account in Bangla, for money out and in', () {
      final out = ok(
        'প্রিয় গ্রাহক, আপনার হিসাব নং XXXX1234 থেকে ৳২,০০০.০০ উত্তোলন করা হয়েছে, ১০-১২-২০২৬। বর্তমান স্থিতি ৳১৮,০০০.০০',
      );
      expect(
        (out.kind, out.fromTail, out.amount, out.balance),
        (Kind.cashWithdrawal, '1234', const Money(200000, 'BDT'), const Money(1800000, 'BDT')),
      );
      final into = ok('আপনার অ্যাকাউন্ট ***5678 এ ৳১০,০০০.০০ জমা হয়েছে। বর্তমান স্থিতি ৳২৮,০০০.০০');
      expect((into.direction, into.toTail, into.amount), (Direction.moneyIn, '5678', const Money(1000000, 'BDT')));
    });
  });

  group("from Mahin's review", () {
    test('a filler such as "OTHER BANK" names nobody', () {
      final r = ok('Dear Customer, BDT 500.00 has been credited to your A/C **1111 from OTHER BANK on 10-Dec-26.');
      expect(r.direction, Direction.moneyIn);
      expect(r.party, isNull);
      expect(
        ok('Dear Customer, BDT 500.00 has been credited to your A/C **1111 from SAMPLE PERSON.').party,
        'SAMPLE PERSON',
      );
    });

    test('a transfer keeps only the purpose of its remarks', () {
      String note(String remarks) => ok(alert(at, 'TRANSFER', '44.00', 'Debit', '10/12/2026', remarks).text).note ?? '';
      expect(
        note('APP Trans, From A/C NO. ****2222 TO: A/C:****5555, SAMPLE PERSON, BANK D LTD., SAMPLE AVENUE, due'),
        'due',
      );
      expect(
        note('APP Trans, BQR From A/C NO. ****2222 TO: A/C:****7777, SAMPLE PHARMACY, com.wallet'),
        'SAMPLE PHARMACY',
      );
      expect(note('rent for May'), 'rent for May');
    });

    test('cash paid in is a move from Cash', () {
      final r = ok('Cash Deposit of BDT 10,000.00 to your A/C **1111 on 10-Dec-26. Available balance BDT 60,000.00.');
      expect(r.direction, Direction.moneyIn);
      expect(r.fromCash, isTrue);
      expect(ok('BDT 500.00 has been credited to your A/C **1111 from SAMPLE PERSON.').fromCash, isFalse);
    });

    test("a payment service's receipt is the person paying, not money in", () {
      final r = ok(
        'Dear Customer, we have received your payment of BDT 4,150.00 for SAMPLE UNIVERSITY. Card: 400000******3333. Transaction ID: AB12CD34EF',
      );
      expect((r.kind, r.direction, r.fromTail), (Kind.spend, Direction.moneyOut, '3333'));
      // The bank's own words about a card bill stay a card payment.
      expect(
        ok('Your payment of BDT 5,000.00 to your credit card **3333 has been received.').direction,
        Direction.moneyIn,
      );
    });
  });
}
