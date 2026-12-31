import 'package:sumbeam_reader/sumbeam_reader.dart';
import 'package:test/test.dart';

import 'samples.dart';

final rows = [for (final a in accounts) AccountRow(a)];

void main() {
  test('a bank’s balance is saved, but never a card’s, because a card states its limit', () {
    final result = ledger([
      cardPurchase('2026-12-08T10:00:00Z', 'SAMPLE SHOP', '1,000', '08/12/26, 04:00:00 PM', '95,000'),
      bankToBank('2026-12-08T11:00:00Z', '2,000', '10,000'),
    ], rows);
    expect(result.entries, hasLength(2));
    expect([for (final b in result.balances) b['account']], ['bank']);
  });

  test('messages about a merged account count for the one it was merged into', () {
    final merged = [
      AccountRow(const Account(id: 'bank', name: 'Bank A', type: 'bank')),
      AccountRow(
        const Account(id: 'old', name: 'Old', type: 'bank', tails: ['1111']),
        mergedInto: 'bank',
      ),
      ...rows.where((r) => r.account.id != 'bank'),
    ];
    final result = ledger([bankToBank('2026-12-08T11:00:00Z', '2,000', '10,000')], merged);
    expect(result.entries.single['from_account'], 'bank');
  });

  test('nothing new appears on a removed account, and what was there stays', () {
    final removed = [
      for (final r in rows) r.account.id == 'card' ? AccountRow(r.account, goneAt: DateTime.utc(2026, 12, 8, 12)) : r,
    ];
    final result = ledger([
      cardPurchase('2026-12-08T10:00:00Z', 'SAMPLE SHOP', '1,000', '08/12/26, 04:00:00 PM', '95,000'),
      cardPurchase('2026-12-08T14:00:00Z', 'OTHER SHOP', '500', '08/12/26, 08:00:00 PM', '94,500'),
    ], removed);
    expect([for (final e in result.entries) e['party']], ['SAMPLE SHOP']);
  });

  test('nothing is asked about a removed account, and its questions come back with it', () {
    const text = 'You spent BDT 250 at SAMPLE SHOP. Card ***3333';
    final messages = [message('BANK A', '2026-12-08T10:00:00Z', text), message('BANK A', '2026-12-08T10:01:00Z', text)];
    final removed = [
      for (final r in rows) r.account.id == 'card' ? AccountRow(r.account, goneAt: DateTime.utc(2026, 12, 8, 12)) : r,
    ];
    expect(ledger(messages, removed).questions, isEmpty);
    expect([for (final q in ledger(messages, rows).questions) q['type']], ['possible_duplicate']);
  });

  test('everything on a closed card keeps counting, and its questions stay', () {
    const text = 'You spent BDT 250 at SAMPLE SHOP. Card ***3333';
    final messages = [
      message('BANK A', '2026-12-08T10:00:00Z', text),
      message('BANK A', '2026-12-08T10:01:00Z', text),
      cardPurchase('2026-12-08T14:00:00Z', 'OTHER SHOP', '500', '08/12/26, 08:00:00 PM', '94,500'),
    ];
    final closed = [
      for (final r in rows) r.account.id == 'card' ? AccountRow(r.account, closedAt: DateTime.utc(2026, 12, 8, 12)) : r,
    ];
    final result = ledger(messages, closed);
    expect([for (final e in result.entries) e['party']], containsAll(['SAMPLE SHOP', 'OTHER SHOP']));
    expect([for (final q in result.questions) q['type']], containsAll(['possible_duplicate', 'card_closed']));
  });

  test('a purchase after closing asks once each time the card is closed, about the first one', () {
    Ledger after(DateTime closedAt) => ledger(
      [
        cardPurchase('2026-12-08T10:00:00Z', 'SAMPLE SHOP', '1,000', '08/12/26, 04:00:00 PM', '95,000'),
        cardPurchase('2026-12-08T14:00:00Z', 'OTHER SHOP', '500', '08/12/26, 08:00:00 PM', '94,500'),
        cardPurchase('2026-12-08T16:00:00Z', 'THIRD SHOP', '200', '08/12/26, 10:00:00 PM', '94,300'),
        cardPaid('2026-12-08T17:00:00Z', '1,000', '08/12/26, 11:00:00 PM', '95,300'),
      ],
      [for (final r in rows) r.account.id == 'card' ? AccountRow(r.account, closedAt: closedAt) : r],
    );
    final first = after(DateTime.utc(2026, 12, 8, 12));
    final asked = first.questions.singleWhere((q) => q['type'] == 'card_closed');
    expect(asked['key'], 'card_closed:card:2026-12-08T12:00:00.000Z');
    final about = first.entries.singleWhere((e) => e['party'] == 'OTHER SHOP');
    expect(asked['detail'], {'account': 'card', 'entry': about['key']});
    expect(
      after(DateTime.utc(2026, 12, 8, 15)).questions.singleWhere((q) => q['type'] == 'card_closed')['key'],
      isNot(asked['key']),
    );
    // A payment or a purchase from before never asks.
    expect(after(DateTime.utc(2026, 12, 8, 16, 30)).questions.where((q) => q['type'] == 'card_closed'), isEmpty);
  });

  test('an account with a blank sender claims only messages without a sender, never a named one', () {
    final blank = AccountRow.fromJson({
      'id': 'blank',
      'name': 'New account',
      'type': 'wallet',
      'tails': [' '],
      'senders': [''],
      'aliases': [''],
    });
    const text =
        'Payment Tk 500.00 to SAMPLE SHOP is successful. Balance Tk 1,500.00. TrxID AAA1BBB2CC at 08/12/2026 16:00';
    final pasted = ledger([message('', '2026-12-08T10:00:00Z', text)], [blank]);
    expect([for (final e in pasted.entries) e['from_account']], ['blank']);
    final named = ledger([message('SamplePay', '2026-12-08T10:00:00Z', text)], [blank]);
    expect(named.entries, isEmpty);
    expect([for (final q in named.questions) q['type']], ['new_account']);
  });

  test('a new card number names the cards its sender already writes about, so the person can say it is the same', () {
    Sample newCard(String sender, String at) => message(
      sender,
      at,
      cardPurchase(at, 'OTHER SHOP', '500', '08/12/26, 08:00:00 PM', '94,500').text.replaceAll('***3333', '***7777'),
    );
    final known = cardPurchase('2026-12-08T10:00:00Z', 'SAMPLE SHOP', '1,000', '08/12/26, 04:00:00 PM', '95,000');
    final same = ledger([known, newCard('noreply@bank-a.example', '2026-12-08T14:00:00Z')], rows);
    final asked = same.questions.singleWhere((q) => q['type'] == 'new_account');
    expect(asked['detail'], containsPair('sameSender', ['card']));
    final other = ledger([known, newCard('alerts@bank-z.example', '2026-12-08T14:00:00Z')], rows);
    expect(other.questions.singleWhere((q) => q['type'] == 'new_account')['detail'], isNot(contains('sameSender')));
  });

  test('a shop seen with and without a place after its name gets one name', () {
    final result = ledger([
      cardPurchase('2026-12-08T10:00:00Z', 'SAMPLE CAFE', '1,000', '08/12/26, 04:00:00 PM', '95,000'),
      cardPurchase('2026-12-09T10:00:00Z', 'SAMPLE CAFE UTTARKHAN', '500', '09/12/26, 04:00:00 PM', '94,500'),
    ], rows);
    expect([for (final e in result.entries) e['party']], ['SAMPLE CAFE', 'SAMPLE CAFE']);
    final alone = ledger([
      cardPurchase('2026-12-09T10:00:00Z', 'SAMPLE CAFE UTTARKHAN', '500', '09/12/26, 04:00:00 PM', '94,500'),
    ], rows);
    expect(alone.entries.single['party'], 'SAMPLE CAFE UTTARKHAN', reason: 'nothing says the last word is a place');
  });

  test('a store number, or a place cut short, still gives one name (C31)', () {
    List<Object?> parties(List<String> shops) => [
      for (final e in ledger([
        for (final (i, shop) in shops.indexed)
          cardPurchase('2026-12-0${i + 1}T10:00:00Z', shop, '100', '0${i + 1}/12/26, 04:00:00 PM', '${90 - i},000'),
      ], rows).entries)
        e['party'],
    ];
    expect(parties(['SAMPLE CAFE', 'SAMPLE CAFE 12']), ['SAMPLE CAFE', 'SAMPLE CAFE']);
    expect(parties(['SAMPLE CAFE Gulsh', 'SAMPLE CAFE GULSHAN']), ['SAMPLE CAFE', 'SAMPLE CAFE']);
    expect(parties(['SAMPLE LTDDhaka', 'SAMPLE LTD']), ['SAMPLE LTD', 'SAMPLE LTD']);
    // Two places with nothing more said stay two shops, and so does a one-word name with a number.
    expect(parties(['SAMPLE CAFE GULSHAN', 'SAMPLE CAFE BANANI']), ['SAMPLE CAFE GULSHAN', 'SAMPLE CAFE BANANI']);
    expect(parties(['ROUTE', 'ROUTE 66']), ['ROUTE', 'ROUTE 66']);
    expect(parties(['SAMPLE MART Pharm', 'SAMPLE MART PHARMACY']), ['SAMPLE MART Pharm', 'SAMPLE MART PHARMACY']);
  });

  test('when unsure, two names stay two shops: a business word, a one-word name, or another category', () {
    List<Object?> parties(String short, String long, {Map<String, String> shops = const {}}) => [
      for (final e in ledger(
        [
          cardPurchase('2026-12-08T10:00:00Z', short, '1,000', '08/12/26, 04:00:00 PM', '95,000'),
          cardPurchase('2026-12-09T10:00:00Z', long, '500', '09/12/26, 04:00:00 PM', '94,500'),
        ],
        rows,
        shops: shops,
      ).entries)
        e['party'],
    ];
    expect(parties('SAMPLE', 'SAMPLE DAIRY'), ['SAMPLE', 'SAMPLE DAIRY']);
    expect(parties('SAMPLE MART', 'SAMPLE MART PHARMACY'), ['SAMPLE MART', 'SAMPLE MART PHARMACY']);
    expect(parties('SAMPLE', 'SAMPLE UTTARKHAN'), ['SAMPLE', 'SAMPLE UTTARKHAN']);
    final apart = {'SAMPLE CAFE': 'food', 'SAMPLE CAFE UTTARKHAN': 'household'};
    expect(parties('SAMPLE CAFE', 'SAMPLE CAFE UTTARKHAN', shops: apart), ['SAMPLE CAFE', 'SAMPLE CAFE UTTARKHAN']);
    final same = {'SAMPLE CAFE': 'food', 'SAMPLE CAFE UTTARKHAN': 'food'};
    expect(parties('SAMPLE CAFE', 'SAMPLE CAFE UTTARKHAN', shops: same), ['SAMPLE CAFE', 'SAMPLE CAFE']);
  });

  test('a card nobody added is asked about once, with its last digits', () {
    final result = ledger([
      cardPurchase('2026-12-08T10:00:00Z', 'SAMPLE SHOP', '1,000', '08/12/26, 04:00:00 PM', '95,000'),
      cardPurchase('2026-12-08T14:00:00Z', 'OTHER SHOP', '500', '08/12/26, 08:00:00 PM', '94,500'),
    ], rows.where((r) => r.account.id != 'card').toList());
    expect(result.entries, isEmpty);
    final asked = result.questions.single;
    expect(asked['key'], 'new_account:3333');
    expect(asked['detail'], containsPair('messages', 2));
    expect(asked['detail'], containsPair('isCard', true));
  });

  test('a card bill is kept for its card, makes no entry, and the newer copy of the same bill wins', () {
    const text = 'Credit Card ending 3333. Total Amount Due: BDT 4,000.00. Payment Due Date: 28/12/2026';
    final result = ledger([
      message('Bank A', '2026-12-10T05:00:00Z', text.replaceFirst('4,000.00', '9,999.00')),
      message('Bank A', '2026-12-10T04:00:00Z', text),
      message('Bank A', '2026-12-10T06:00:00Z', 'Credit Card ending 7777. Total Amount Due: BDT 1.00'),
    ], rows);
    expect(result.entries, isEmpty);
    expect(result.bills, hasLength(1));
    expect(result.bills.single, containsPair('amount_minor', 999900));
    expect(result.bills.single, containsPair('card', 'card'));
    expect(result.bills.single, containsPair('due_on', '2026-12-28'));
  });

  group('a shop that sends a corrected receipt', () {
    final withCash = [...rows, AccountRow(const Account(id: 'cash', name: 'Cash', type: 'cash'))];
    String receipt(String total, {String order = '', String time = '10/12/2026 08:30 PM'}) =>
        'Sample Rides\n${order.isEmpty ? '' : 'Order No: $order\n'}Date: $time\nTrip fare: Tk 300.00\n'
        'Total: Tk $total\nPayment method: Cash';
    List<String> asked(Ledger l) => [for (final q in l.questions) q['type']! as String];

    test('keeps one entry with the newer amount, when the order or the time is the same', () {
      for (final (first, second) in [
        (receipt('300.00', order: 'AB12345'), receipt('350.00', order: 'AB12345', time: '10/12/2026 09:10 PM')),
        (receipt('300.00'), receipt('350.00')),
      ]) {
        final l = ledger([
          message('receipts@rides.example', '2026-12-10T14:35:00Z', first),
          message('receipts@rides.example', '2026-12-10T15:20:00Z', second),
        ], withCash);
        expect([for (final e in l.entries) e['amount_minor']], [35000]);
        expect(l.entries.single['messages'], hasLength(2));
        expect(asked(l), ['check_reading']);
      }
    });

    test('keeps two entries for two orders, or two rides at other times', () {
      for (final (first, second) in [
        (receipt('300.00', order: 'AB12345'), receipt('350.00', order: 'CD67890')),
        (receipt('300.00'), receipt('350.00', time: '10/12/2026 11:45 PM')),
      ]) {
        final l = ledger([
          message('receipts@rides.example', '2026-12-10T14:35:00Z', first),
          message('receipts@rides.example', '2026-12-10T18:00:00Z', second),
        ], withCash);
        expect(l.entries, hasLength(2));
      }
    });

    test('with no order number and no time to go by, both receipts stay and the older one is asked about', () {
      String dated(String total) => 'Sample Rides\nDate: 10/12/2026\nTotal: Tk $total\nPayment method: Cash';
      final l = ledger([
        message('receipts@rides.example', '2026-12-10T14:35:00Z', dated('300.00')),
        message('receipts@rides.example', '2026-12-10T15:20:00Z', dated('350.00')),
      ], withCash);
      expect([for (final e in l.entries) e['amount_minor']]..sort(), [30000, 35000]);
      final ask = l.questions.where((q) => q['type'] == 'possible_duplicate').single;
      final newer = l.entries.firstWhere((e) => e['amount_minor'] == 35000)['key'];
      final older = l.entries.firstWhere((e) => e['amount_minor'] == 30000)['key'];
      // The app holds the last one until answered: "Just one" keeps the newer amount, "Two payments" adds the older.
      expect(ask['about'], [newer, older]);
      expect(asked(l)..sort(), ['check_reading', 'possible_duplicate']);
    });
  });

  test('a card whose bills never say when they are due is asked about once, by the card', () {
    const noDay = 'Credit Card ending 3333. Total Amount Due: BDT 4,000.00.';
    final asked = ledger([
      message('Bank A', '2026-11-10T04:00:00Z', noDay),
      message('Bank A', '2026-12-10T04:00:00Z', noDay),
    ], rows).questions.where((q) => q['type'] == 'bill_due');
    expect([for (final q in asked) q['key']], ['bill_due:card']);
    expect((asked.single['detail']! as Map)['billed_on'], '2026-12-10');

    final dayKnown = ledger([
      message('Bank A', '2026-11-10T04:00:00Z', '$noDay Payment Due Date: 28/11/2026'),
      message('Bank A', '2026-12-10T04:00:00Z', noDay),
    ], rows);
    expect(dayKnown.questions.where((q) => q['type'] == 'bill_due'), isEmpty);
  });

  group('a card’s amount left and how its limit works (CC19, CC21)', () {
    Ledger read(String balance, {String? kind}) => ledger(
      [cardPurchase('2026-12-08T10:00:00Z', 'CLOUD SERVICE', '20.00', '08/12/26, 04:00:00 PM', balance, 'USD')],
      [for (final r in rows) r.account.id == 'card' ? AccountRow(r.account, limitKind: kind) : r],
    );
    List<Object?> asked(Ledger l) => [for (final q in l.questions) q['type']];

    test('an amount left in dollars is kept, with its currency, and shows two parts without asking', () {
      final result = read('USD 915.00');
      expect(result.entries.single['card_left'], [
        {'account': 'card', 'minor': 91500, 'currency': 'USD', 'named': true},
      ]);
      expect(asked(result), isNot(contains('limit_kind')));
      expect(guessedLimitKind(result.entries, 'card'), 'parts');
    });

    test('a bare amount left can’t say which part it is, so the Inbox asks', () {
      final result = read('95,000.00');
      expect((result.entries.single['card_left']! as List).single, isNot(contains('named')));
      expect(result.questions.singleWhere((q) => q['type'] == 'limit_kind')['key'], 'limit_kind:card');
    });

    test('a reading saved before the currency was noted, whose text is gone, still counts and only asks', () {
      final fresh = cardPurchase(
        '2026-12-08T10:00:00Z',
        'CLOUD SERVICE',
        '20.00',
        '08/12/26, 04:00:00 PM',
        'USD 915.00',
        'USD',
      );
      final saved = (fresh.result.toJson()['reading']! as Map<String, Object?>)..remove('balanceNamed');
      final old = Message.fromJson({
        'id': fresh.id,
        'channel': fresh.channel,
        'sender': fresh.sender,
        'receivedAt': fresh.receivedAt.toIso8601String(),
        'result': {...fresh.result.toJson(), 'reading': saved},
      });
      final result = ledger([old], rows);
      expect((result.entries.single['card_left']! as List).single, isNot(contains('named')));
      expect(guessedLimitKind(result.entries, 'card'), isNull);
      expect([for (final q in result.questions) q['type']], contains('limit_kind'));
    });

    test('the person’s choice wins, and a later alert that disagrees asks once more', () {
      expect(asked(read('95,000.00', kind: 'one')), isNot(contains('limit_kind')));
      expect(asked(read('USD 915.00', kind: 'parts')), isNot(contains('limit_kind')));
      final disagrees = read('USD 915.00', kind: 'one').questions.singleWhere((q) => q['type'] == 'limit_kind');
      expect(disagrees['key'], startsWith('limit_kind:card:'));
    });
  });

  test('a refund inside a shop’s own app asks to cancel the purchase from that shop', () {
    final buy = cardPurchase('2026-12-08T10:00:00Z', 'SAMPLE FOOD', '450.00', '08/12/26, 04:00:00 PM', '95,000');
    final refund = message(
      'orders@samplefood.example',
      '2026-12-09T10:00:00Z',
      'Your refund of Tk 450.00 for order #AB123456 has been added to your Sample Food wallet.',
    );
    final result = ledger([buy, refund], rows);
    final q = result.questions.singleWhere((q) => q['type'] == 'possible_payback');
    expect(q['detail'], containsPair('purchases', [buy.id]));
    expect(result.questions.where((q) => q['type'] == 'new_account'), isEmpty);

    // With no purchase from that shop, nothing is saved or asked, as before.
    final alone = ledger([refund], rows);
    expect(alone.entries, isEmpty);
    expect(alone.questions, isEmpty);
  });
}
