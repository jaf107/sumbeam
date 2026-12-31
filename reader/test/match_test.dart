import 'package:sumbeam_reader/sumbeam_reader.dart';
import 'package:test/test.dart';

import 'samples.dart';

MatchResult run(List<Message> messages) => match(messages, accounts);

List<String> asked(MatchResult r) => [for (final q in r.questions) q.type];

/// A card purchase on 8 December. [time] is in UTC, and the message prints it in Dhaka time.
Message buy(String time, String amount, String balance, [String shop = 'SAMPLE SHOP', String currency = 'BDT']) {
  final [hour, minute, second] = time.split(':');
  final dhaka = int.parse(hour) + 6;
  final twelve = (dhaka % 12 == 0 ? 12 : dhaka % 12).toString().padLeft(2, '0');
  final printed = '08/12/26, $twelve:$minute:$second ${dhaka >= 12 ? 'PM' : 'AM'}';
  return cardPurchase('2026-12-08T${time}Z', shop, amount, printed, balance, currency);
}

void main() {
  test('the same purchase by email and SMS is one entry', () {
    final r = run([
      buy('10:07:32', '1,395', '95,000'),
      message(
        'BANK A',
        '2026-12-08T10:07:40Z',
        'BDT 1,395 transacted at SAMPLE SHOP on 08/12/26 [04:07:30 PM BST] using Card#***3333. Available balance: BDT 95,000. Helpline 00000',
      ),
    ]);
    expect(r.entries.single.messages, hasLength(2));
    expect(r.questions, isEmpty);
  });

  test('a blank zero balance does not stop a merge or break the balance check', () {
    final r = run([
      buy('11:00:00', '100', '99,900'),
      buy('11:59:10', '4,000', '95,900'),
      message(
        'app@bank-a.example',
        '2026-12-08T11:59:11Z',
        'You have performed the following transaction\n| *From :* | | X 5000-00XX-XXXX-3333 |\n| *Merchant Name* | | SAMPLE SHOP |\n| *Amount* | | BDT 4,000.00 |\n| *Available Balance* | | BDT 0.00 |\n| *Payment Type* | | Scan to Pay |',
      ),
    ]);
    expect(r.entries, hasLength(2));
    expect(r.questions, isEmpty);
  });

  test('two equal purchases stay separate when the balance dropped twice', () {
    final r = run([buy('10:00:00', '250', '9,750'), buy('10:01:00', '250', '9,500')]);
    expect(r.entries, hasLength(2));
    expect(r.questions, isEmpty);
  });

  test('two equal alerts with no balance become a question', () {
    const text = 'You spent BDT 250 at SAMPLE SHOP. Card ***3333';
    final r = run([message('BANK A', '2026-12-08T10:00:00Z', text), message('BANK A', '2026-12-08T10:01:00Z', text)]);
    expect(asked(r), ['possible_duplicate']);
  });

  test('charges given back without a message are noticed, and the final charge is kept', () {
    final r = run([
      buy('10:59:00', '10', '100,000', 'CAFE'),
      buy('11:40:35', '2,500', '97,500'),
      buy('11:41:09', '2,500', '95,000'), // both charged
      buy('11:47:21', '1', '99,999'), // both came back
      buy('11:51:01', '2,500', '97,500'), // the 1 came back, then the real charge
      buy('11:54:36', '300', '97,200'),
    ]);
    expect(r.entries, hasLength(6));
    expect(asked(r), ['possible_reversal', 'possible_reversal']);
    final kept = r.entries.where((e) => !e.maybeReversed).fold(0, (sum, e) => sum + e.amount.minor);
    expect(kept, 281000);
  });

  test('a hold that is later released is not spending', () {
    final r = run([
      buy('10:00:00', '100', '50,000'),
      buy('11:00:00', '500', '39,500'),
      buy('12:00:00', '500', '49,000'),
    ]);
    expect(r.questions, isEmpty);
    expect(r.explained.first.minor, 1000000);
  });

  test('foreign spending costs what left the taka balance', () {
    final r = run([buy('10:00:00', '100', '50,000'), buy('11:00:00', '20', '47,491.20', 'SOFTWARE CO', 'USD')]);
    expect(r.entries[1].taka, 250880);
    expect(r.questions, isEmpty);
  });

  test('an odd foreign amount is not forced onto a purchase', () {
    final r = run([buy('10:00:00', '100', '50,000'), buy('11:00:00', '20', '40,000', 'SOFTWARE CO', 'USD')]);
    // Counted at about the usual rate. Only what is too much is asked about.
    expect((r.entries[1].taka, r.entries[1].isRough), (250000, true));
    expect((r.questions.single as MissingMoney).minor, -750000);
  });

  test('a currency seen for the first time does not hide a missed purchase', () {
    final fits = run([buy('10:00:00', '100', '50,000'), buy('11:00:00', '20', '48,060', 'HOTEL', 'SGD')]);
    expect((fits.entries[1].taka, fits.entries[1].isRough), (194000, false));
    expect(fits.questions, isEmpty);
    final hides = run([buy('10:00:00', '100', '50,000'), buy('11:00:00', '20', '45,080', 'HOTEL', 'SGD')]);
    expect((hides.entries[1].taka, hides.entries[1].isRough), (192000, true));
    expect((hides.questions.single as MissingMoney).minor, -300000);
  });

  test('the first message about a card can be in dollars', () {
    final r = run([buy('10:00:00', '20', '50,000', 'SOFTWARE CO', 'USD')]);
    expect((r.entries.single.taka, r.entries.single.isRough), (250000, true));
    expect(r.questions, isEmpty);
  });

  test('a small change after a foreign purchase corrects its cost', () {
    final r = run([
      buy('10:00:00', '100', '50,000'),
      buy('11:00:00', '20', '47,491.20', 'SOFTWARE CO', 'USD'),
      buy('12:00:00', '100', '47,386.20'),
    ]);
    expect(r.entries[1].taka, 251380);
    expect(r.questions, isEmpty);
  });

  test('a card with a separate dollar limit gets its taka cost when the bill is paid', () {
    final r = run([
      dualCard('2026-12-08T10:00:00Z', 'PURCHASE', '100', 'BDT', '12/8/2026 4:00:00 PM', '200000'),
      dualCard('2026-12-08T11:00:00Z', 'PAYMENT', '400', 'USD', '12/8/2026 5:00:00 PM', 'USD 1000.00'),
      dualCard('2026-12-08T12:00:00Z', 'PURCHASE', '80', 'BDT', '12/8/2026 6:00:00 PM', '149920'),
    ]);
    expect(r.entries[1].taka, 5000000);
    expect(r.questions, isEmpty);
  });

  test('taka moved into the dollar part is a move inside the card, not a payment from nowhere (CC20)', () {
    final r = run([
      dualCard('2026-12-08T10:00:00Z', 'PURCHASE', '100', 'BDT', '12/8/2026 4:00:00 PM', '200000'),
      dualCard('2026-12-08T11:00:00Z', 'PAYMENT', '400', 'USD', '12/8/2026 5:00:00 PM', 'USD 1000.00'),
      dualCard('2026-12-08T12:00:00Z', 'PURCHASE', '80', 'BDT', '12/8/2026 6:00:00 PM', '149920'),
    ]);
    final e = r.entries[1];
    expect((e.kind, e.from, e.to, e.taka), (Kind.transfer, 'dual', 'dual', 5000000));
    expect(r.questions, isEmpty);
  });

  test('a dollar payment with no fall in the taka part stays a card payment', () {
    final r = run([
      dualCard('2026-12-08T10:00:00Z', 'PURCHASE', '100', 'BDT', '12/8/2026 4:00:00 PM', '200000'),
      dualCard('2026-12-08T11:00:00Z', 'PAYMENT', '400', 'USD', '12/8/2026 5:00:00 PM', 'USD 1000.00'),
      dualCard('2026-12-08T12:00:00Z', 'PURCHASE', '80', 'BDT', '12/8/2026 6:00:00 PM', '199920'),
    ]);
    final e = r.entries[1];
    expect((e.kind, e.from, e.to), (Kind.cardPayment, null, 'dual'));
  });

  test('a purchase on a separate dollar limit counts at about the last rate, and exactly once the bill is paid', () {
    final spent = [
      dualCard('2026-12-08T09:00:00Z', 'PURCHASE', '100', 'BDT', '12/8/2026 3:00:00 PM', '200000'),
      dualCard('2026-12-08T10:00:00Z', 'PURCHASE', '120', 'USD', '12/8/2026 4:00:00 PM', 'USD 880.00'),
    ];
    final before = run(spent).entries[1];
    expect((before.taka, before.isRough), (1500000, true));

    final r = run([
      ...spent,
      dualCard('2026-12-20T11:00:00Z', 'PAYMENT', '120', 'USD', '12/20/2026 5:00:00 PM', 'USD 1000.00'),
      dualCard('2026-12-20T12:00:00Z', 'PURCHASE', '80', 'BDT', '12/20/2026 6:00:00 PM', '184800'),
      dualCard('2026-12-21T10:00:00Z', 'PURCHASE', '10', 'USD', '12/21/2026 4:00:00 PM', 'USD 990.00'),
    ]);
    expect((r.entries[2].taka, r.entries[2].isRough), (1512000, false)); // the bill, at 126 taka
    expect((r.entries[1].taka, r.entries[1].isRough), (1512000, false));
    expect((r.entries[4].taka, r.entries[4].isRough), (126000, true)); // not on a paid bill yet
    expect(r.questions, isEmpty);
  });

  group('the day\'s rate (C34)', () {
    final spent = [
      dualCard('2026-12-08T09:00:00Z', 'PURCHASE', '100', 'BDT', '12/8/2026 3:00:00 PM', '200000'),
      dualCard('2026-12-08T10:00:00Z', 'PURCHASE', '120', 'USD', '12/8/2026 4:00:00 PM', 'USD 880.00'),
    ];
    double? cost(Map<String, double> days) => match(spent, accounts, dayRates: {'USD': days}).entries[1].taka! / 12000;

    test('comes before the fixed table, from the newest day up to the purchase', () {
      expect(cost({'2026-12-08': 122}), 122);
      expect(cost({'2026-12-07': 122, '2026-12-09': 123}), 122);
      expect(
        match(
          spent,
          accounts,
          dayRates: {
            'USD': {'2026-12-08': 122},
          },
        ).entries[1].isRough,
        isTrue,
      );
    });

    test('a later day only when no earlier one is kept, and only within a week', () {
      expect(cost({'2026-12-10': 123}), 123);
      expect(cost({'2026-11-20': 121, '2026-12-10': 123}), 125); // the fixed table
      expect(cost({'2026-11-30': 121}), 125);
    });

    test('the person\'s own recent rate comes first, and the bank\'s taka is never changed', () {
      final paid = [
        ...spent,
        dualCard('2026-12-20T11:00:00Z', 'PAYMENT', '120', 'USD', '12/20/2026 5:00:00 PM', 'USD 1000.00'),
        dualCard('2026-12-20T12:00:00Z', 'PURCHASE', '80', 'BDT', '12/20/2026 6:00:00 PM', '184800'),
        dualCard('2026-12-21T10:00:00Z', 'PURCHASE', '10', 'USD', '12/21/2026 4:00:00 PM', 'USD 990.00'),
        dualCard('2027-01-25T10:00:00Z', 'PURCHASE', '10', 'USD', '1/25/2027 4:00:00 PM', 'USD 980.00'),
      ];
      final days = {'2026-12-08': 120.0, '2026-12-21': 120.0, '2027-01-25': 123.0};
      final r = match(paid, accounts, dayRates: {'USD': days});
      expect((r.entries[1].taka, r.entries[1].isRough), (1512000, false)); // the bank's taka
      expect((r.entries[4].taka, r.entries[4].isRough), (126000, true)); // own rate, a day old
      expect((r.entries[5].taka, r.entries[5].isRough), (123000, true)); // own rate too old, so the day's
      // Without a day's rate, an old own rate still beats the fixed table.
      expect(match(paid, accounts).entries[5].taka, 126000);
    });

    test('reads the rows of the rates table', () {
      final rates = dayRates([
        {'day': '2026-12-30', 'currency': 'USD', 'taka': 125.4},
        {'day': '2026-12-31T00:00:00.000Z', 'currency': 'USD', 'taka': '125.5'},
      ]);
      expect(rates, {
        'USD': {'2026-12-30': 125.4, '2026-12-31': 125.5},
      });
    });
  });

  test('one email that comes late does not make three false questions', () {
    // Bought at 10:30, but its email came after the one about 11:00.
    final late = cardPurchase('2026-12-08T11:20:00Z', 'SLOW SHOP', '500', '08/12/26, 04:30:00 PM', '49,500');
    final r = run([
      buy('10:00:00', '100', '50,000'),
      buy('11:00:00', '200', '49,300'),
      late,
      buy('12:00:00', '300', '49,000'),
    ]);
    expect(r.entries, hasLength(4));
    expect(r.questions, isEmpty);
  });

  test('a card that rose by what left the bank points at that payment', () {
    final r = run([
      buy('10:00:00', '100', '50,000'),
      alert('2026-12-08T10:20:00Z', 'TRANSFER', '3,000.00', 'Debit', '08/12/2026', 'BILL CENTRE'),
      buy('11:00:00', '100', '52,900'),
    ]);
    final missing = r.questions.whereType<MissingMoney>().single;
    expect((missing.account, missing.minor), ('card', 300000));
    expect(missing.related, [r.entries[1].id]);
  });

  test('a bill paid from your own bank is one transfer', () {
    final r = run([
      bankToCard('2026-12-08T10:00:00Z', '4,000.00', '60,000.00'),
      cardPaid('2026-12-08T10:00:40Z', '4,000', '2026-12-08 04:00:00 PM', '99,000'),
    ]);
    final e = r.entries.single;
    expect((e.kind, e.from, e.to), (Kind.transfer, 'bank', 'card'));
  });

  test('three messages for one bill payment that arrives next day are one transfer', () {
    final r = run([
      appTransfer('2026-12-16T06:43:11Z', '50000', '26-12-16 12:43:11', '5000000000004444', '10000001'),
      alert(
        '2026-12-16T06:43:34Z',
        'TRANSFER',
        '50,000.00',
        'Debit',
        '17/12/2026',
        'APP Trans, From A/C NO. 0002-0210002222 TO: A/C:5000000000004444 , X, BANK C',
      ),
      dualCard('2026-12-17T11:53:34Z', 'PAYMENT', '50000', 'BDT', '12/17/2026 5:53:32 PM', '416840'),
    ]);
    final e = r.entries.single;
    expect((e.kind, e.from, e.to, e.messages.length), (Kind.transfer, 'savings', 'dual', 3));
  });

  test('a move between your banks pairs across the weekend but not after three working days', () {
    final out = bankToBank('2026-12-10T10:00:00Z', '100,000.00', '50,000.00'); // Thursday
    Message arrive(int day) =>
        alert('2026-12-${day}T11:00:00Z', 'TRANSFER', '1,00,000.00', 'Credit', '$day/12/2026', 'BEFTN Inward');
    expect(run([out, arrive(15)]).entries, hasLength(1));
    expect(run([out, arrive(17)]).entries, hasLength(2));
  });

  test('money sent to someone else is not your own transfer', () {
    final r = run([appTransfer('2026-12-08T10:00:00Z', '6600', '26-12-08 16:00:00', '0002-0210009999', '10000002')]);
    expect((r.entries.single.kind, r.entries.single.to), (Kind.transferOut, 'ext:9999'));
  });

  test("someone else's account with the same ending is not mistaken for yours", () {
    Message toAccount(String at, String amount, String to, String balance) => message(
      'app@bank-a.example',
      at,
      'Dear Customer,\n\nYour A/C: 1**1111 has been Debited by Tk $amount and Credited to A/C: $to. Your A/C balance is now Tk. $balance',
    );
    final r = run([
      toAccount('2026-12-08T10:00:00Z', '31,000.00', '90000**111', '100,000.00'),
      toAccount('2026-12-08T11:00:00Z', '1,000.00', '1**1111', '99,000.00'),
    ]);
    expect([for (final e in r.entries) e.kind], everyElement(Kind.transferOut));
    expect([for (final e in r.entries) e.from], everyElement('bank'));
    expect([for (final e in r.entries) e.to], ['ext:111', 'ext:1111']);
    expect(r.questions, isEmpty);
  });

  Message refund(String text) => message('BANK A', '2026-12-09T10:00:00Z', text);
  List<String> refunded(MatchResult r) => r.questions.whereType<PossiblePayback>().single.purchases;

  test('a refund finds its purchase by the shop, and otherwise by the exact amount', () {
    final cafe = buy('09:00:00', '900', '99,100', 'SAMPLE CAFE');
    final shop = buy('10:00:00', '900', '98,200');
    final other = buy('11:00:00', '700', '97,500', 'BOOKS');
    final before = [cafe, shop, other];
    final named = run([...before, refund('Refund of BDT 300.00 from BOOKS credited to Card ***3333.')]);
    expect(refunded(named), [other.id]);
    final nameless = run([...before, refund('Refund of BDT 700.00 credited to Card ***3333.')]);
    expect(refunded(nameless), [other.id]);
    // Two fit, so the person picks.
    final either = run([...before, refund('Refund of BDT 900.00 credited to Card ***3333.')]);
    expect(refunded(either), [cafe.id, shop.id]);
    // More than any purchase cost.
    final none = run([...before, refund('Refund of BDT 5,000.00 credited to Card ***3333.')]);
    expect(none.questions.whereType<PossiblePayback>(), isEmpty);
  });

  test('cash from an ATM goes to Cash, when the person keeps cash', () {
    final atm = alert('2026-12-08T10:00:00Z', 'ATM Cash', '1,000.00', 'Debit', '08/12/2026', 'SAMPLE ATM');
    const cash = Account(id: 'cash', name: 'Cash', type: 'cash');
    final entry = match([atm], [...accounts, cash]).entries.single;
    expect((entry.kind, entry.to), (Kind.cashWithdrawal, 'cash'));
    expect(run([atm]).entries.single.to, isNull);
  });

  test('money that moved without a message becomes a question', () {
    final r = run([
      bankToCard('2026-12-08T10:00:00Z', '4,000.00', '60,000.00'),
      bankToCard('2026-12-09T10:00:00Z', '1,000.00', '89,000.00'),
    ]);
    expect((r.questions.single as MissingMoney).minor, 3000000);
  });

  test('income that arrives every month without a message is pointed out', () {
    final r = run([
      bankToCard('2026-10-20T10:00:00Z', '1,000.00', '10,000.00'),
      bankToCard('2026-10-26T10:00:00Z', '1,000.00', '59,000.00'),
      bankToCard('2026-11-20T10:00:00Z', '1,000.00', '58,000.00'),
      bankToCard('2026-11-25T10:00:00Z', '1,000.00', '107,000.00'),
    ]);
    final missing = r.questions.cast<MissingMoney>();
    expect([for (final q in missing) q.minor], [5000000, 5000000]);
    expect([for (final q in missing) q.hint], everyElement('the same amount moved about a month apart'));
    expect([for (final q in missing) q.monthAgo], [null, missing.first.before]);
  });

  test('a detail in the second message settles a doubt from the first', () {
    final r = run([
      appTransfer(
        '2026-12-08T04:57:35Z',
        '460',
        '26-12-08 10:57:35',
        '9000000000000000001',
        '10000003',
        'QR Transaction Transfer',
      ),
      alert(
        '2026-12-08T04:58:52Z',
        'TRANSFER',
        '460.00',
        'Debit',
        '08/12/2026',
        'APP Trans, BQR TO: A/C:9000000000000000001 , SAMPLE PHARMACY',
      ),
    ]);
    expect(r.entries.single.kind, Kind.spend);
    expect(r.questions, isEmpty);
  });

  test('cash paid into an account moves from Cash, and a receipt joins its card purchase', () {
    const cash = Account(id: 'cash', name: 'Cash', type: 'cash');
    final deposit = message(
      'noreply@bank-a.example',
      '2026-12-08T10:00:00Z',
      'Cash Deposit of BDT 10,000.00 to your A/C **1111 on 08-Dec-26 by SAMPLE PERSON.',
    );
    final named = match([deposit], [...accounts, cash]);
    final moved = named.entries.single;
    expect((moved.kind, moved.from, moved.to, moved.party), (Kind.transfer, 'cash', 'bank', null));
    final asking = named.questions.whereType<CheckReading>().single;
    expect(asking.entries, [moved.id]);
    expect(asking.paidInBy, 'SAMPLE PERSON');
    // With no name on it, the cash is the person's own, and nothing is asked.
    final noName = message(
      'noreply@bank-a.example',
      '2026-12-08T10:00:00Z',
      'Cash Deposit of BDT 10,000.00 to your A/C **1111 on 08-Dec-26.',
    );
    final quiet = match([noName], [...accounts, cash]);
    expect(quiet.entries.single.from, 'cash');
    expect(quiet.questions, isEmpty);

    final r = run([
      buy('09:00:00', '4,150', '95,850', 'SAMPLE PAY*UNIVERSITY'),
      message(
        'receipt@pay.example',
        '2026-12-08T09:01:00Z',
        'Dear Customer, we have received your payment of BDT 4,150.00 for SAMPLE UNIVERSITY. Card: 400000******3333. Transaction ID: AB12CD34EF',
      ),
    ]);
    expect(r.entries.single.messages, hasLength(2));
    expect(r.entries.single.kind, Kind.spend);
  });

  test('old SMS sent on together keep the date they print, not the day they arrived', () {
    final r = run([
      // Sent on in one run on 28 December, newest first.
      sendMoney('2026-12-28T10:00:00Z', '200.00', '800.00', '06/10/2026 18:00', 'BB12CD34EF'),
      sendMoney('2026-12-28T10:00:01Z', '500.00', '1,000.00', '05/10/2026 09:30'),
      // A fresh one prints a time within the day, so its arrival stays.
      sendMoney('2026-12-28T10:05:00Z', '100.00', '700.00', '28/12/2026 16:04', 'CC12CD34EF'),
    ]);
    expect(
      [for (final e in r.entries) e.at],
      [DateTime.utc(2026, 10, 5, 3, 30), DateTime.utc(2026, 10, 6, 12), DateTime.utc(2026, 12, 28, 10, 5)],
    );
    expect([for (final e in r.entries) e.from], everyElement('wallet'));
    expect(r.questions, isEmpty, reason: 'in date order the balances add up');
  });

  test('a card charge given back days later with no message is asked about, as a failed payment', () {
    final r = run([
      buy('10:00:00', '50,000.00', '100,000'),
      // A failed charge tried again a minute later. Both left the card.
      buy('10:02:00', '1,200.00', '98,800'),
      buy('10:03:00', '1,200.00', '97,600'),
      cardPurchase('2026-12-09T10:00:00Z', 'SAMPLE CAFE', '300.00', '09/12/26, 04:00:00 PM', '97,300'),
      cardPurchase('2026-12-11T10:00:00Z', 'SAMPLE BOOKS', '500.00', '11/12/26, 04:00:00 PM', '96,800'),
      // A week later the bank gave one back, so the card has 1,200 more than the entries say.
      cardPurchase('2026-12-15T10:00:00Z', 'SAMPLE MART', '700.00', '15/12/26, 04:00:00 PM', '97,300'),
    ]);
    final q = r.questions.single as PossibleReversal;
    expect(q.minor, 120000);
    expect(q.entries, [r.entries[1].id]);
  });

  test('a card check given back later is asked about, but not when two charges could be it', () {
    List<Message> check(String second, String left, String last) => [
      buy('10:00:00', '50,000.00', '100,000'),
      buy('10:05:00', '10.00', '99,990', 'SAMPLE APP'),
      cardPurchase('2026-12-10T10:00:00Z', 'SAMPLE CAFE', second, '10/12/26, 04:00:00 PM', left),
      // By now the bank gave the 10 back.
      cardPurchase('2026-12-13T10:00:00Z', 'SAMPLE MART', '700.00', '13/12/26, 04:00:00 PM', last),
    ];
    final r = run(check('300.00', '99,690', '99,000'));
    expect((r.questions.single as PossibleReversal).entries, [r.entries[1].id]);
    expect(asked(run(check('10.00', '99,980', '99,290'))), isNot(contains('possible_reversal')));
  });

  test('a retry whose alert shows the same amount left asks whether it failed', () {
    final r = run([
      buy('10:00:00', '50,000.00', '100,000'),
      buy('10:02:00', '1,200.00', '98,800'),
      buy('10:05:00', '1,200.00', '98,800'),
    ]);
    expect(asked(r), ['possible_reversal']);
  });
}
