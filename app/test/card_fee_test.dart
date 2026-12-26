import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/look/looks.dart';
import 'package:sumbeam/made_up/december.dart';
import 'package:sumbeam/money/account.dart';
import 'package:sumbeam/money/card_fee.dart';
import 'package:sumbeam/money/changes.dart';
import 'package:sumbeam/money/coming_up.dart';
import 'package:sumbeam/money/days.dart';
import 'package:sumbeam/money/entry.dart';
import 'package:sumbeam/money/fee_year.dart';
import 'package:sumbeam/money/my_money.dart';
import 'package:sumbeam/money/taka.dart';

import 'support.dart';

final _today = day(2026, 12, 25);

Entry _buy(
  String id,
  DateTime on, {
  int amount = 100,
  String account = 'Card',
  EntryKind kind = EntryKind.spent,
  Interest? interest,
  Fee? fee,
}) => Entry(
  id: id,
  kind: kind,
  day: on,
  name: id,
  category: 'Food',
  amount: taka(amount),
  account: account,
  source: EntrySource.email,
  interest: interest,
  fee: fee,
);

MyMoney _money(CardFee? fee, List<Entry> entries, {DateTime? today}) => MyMoney(
  today: today ?? _today,
  accounts: [Account(name: 'Card', kind: AccountKind.card, amount: taka(1000), fee: fee)],
  entries: entries,
);

FeeYear _year(CardFee fee, List<Entry> entries, {DateTime? today}) {
  final money = _money(fee, entries, today: today);
  return money.feeYearOf(money.accounts.first)!;
}

final _start = day(2026, 6, 30);
const _five = FeeTarget(FeeCount.purchases, 5);
List<Entry> _bought(int count, {DateTime? on}) => [
  for (var i = 0; i < count; i++) _buy('buy$i', on ?? day(2026, 12, 1)),
];

MyMoney _withCard(String name, Account Function(Account) change) =>
    december.copyWith(accounts: [for (final a in december.accounts) a.name == name ? change(a) : a]);

Future<void> _openCard(WidgetTester tester, String name) async {
  await tap(tester, 'Accounts');
  await scrollTo(tester, button(RegExp('^$name,')));
  await tap(tester, RegExp('^$name,'));
}

Future<void> _type(WidgetTester tester, String number) async {
  for (final digit in number.split('')) {
    await tester.tap(button(digit));
  }
  await tester.pumpAndSettle();
  await tap(tester, 'Save');
}

void main() {
  setUpAll(loadFonts);
  WidgetController.hitTestWarningShouldBeFatal = true;

  group('what counts', () {
    test('only purchases on this card, since the year began', () {
      final year = _year(CardFee(target: _five, startsOn: _start), [
        _buy('counts', day(2026, 7, 1)),
        _buy('last year', day(2026, 6, 29)),
        _buy('other card', _today, account: 'Bank'),
        _buy('bill or top-up', _today, kind: EntryKind.moved),
        _buy('interest', _today, interest: Interest.charged),
        _buy('sms fee', _today, fee: Fee.other),
      ]);
      expect(year.counted.map((e) => e.id), ['counts']);
      expect(year.title, '1 of 5 purchases');
      expect(year.detail, '4 more by 30 June');
    });

    test('another card and left out purchases follow the person’s choice', () {
      final entries = [_buy('a', _today), _buy('b', _today), _buy('c', _today, account: 'Second')];
      final fee = CardFee(target: _five, startsOn: _start, leftOut: const {'a'}, alsoCards: const {'Second'});
      expect(_year(fee, entries).counted.map((e) => e.id).toSet(), {'b', 'c'});
    });

    test('a share a friend paid back stays on the card', () {
      final fee = CardFee(target: FeeTarget(FeeCount.spending, taka(1000)), startsOn: _start);
      final year = _year(fee, [_buy('dinner', _today, amount: 600).copyWith(paidBack: taka(300))]);
      expect(year.title, '৳600 of ৳1,000 spent');
    });
  });

  group('what it says', () {
    test('never "waived" until the person says so', () {
      final fee = CardFee(target: _five, startsOn: _start);
      final reached = _year(fee, _bought(5));
      expect(reached.title, 'Target reached by our count');
      expect(reached.note, 'Fee target reached');
      expect(_year(fee.copyWith(mustAsk: (false,)), _bought(5)).note, isNull);
      expect(_year(fee.copyWith(isWaived: true), _bought(5)).title, 'Fee waived');
    });

    test('not sure: at least, and no deadline without a date', () {
      final year = _year(const CardFee(target: _five, isUnsure: true), _bought(2));
      expect(year.title, 'At least 2 purchases');
      expect(year.detail, 'You need 5. Fee date not known. Earlier ones may be missing.');
      expect(year.isBehind, isFalse);
    });

    test('falling behind only in the last 60 days', () {
      final fee = CardFee(target: _five, startsOn: day(2026, 3, 1));
      expect(_year(fee, _bought(2)).isBehind, isFalse);
      expect(_year(fee, _bought(2), today: day(2027, 1, 10)).isBehind, isTrue);
      expect(_year(fee, _bought(4), today: day(2027, 1, 3)).isBehind, isTrue);
      expect(_year(fee, _bought(5), today: day(2027, 1, 10)).isBehind, isFalse);
    });

    test('never pushes to spend more than the fee', () {
      final fee = CardFee(target: FeeTarget(FeeCount.spending, taka(50000)), startsOn: _start, fee: taka(5000));
      expect(_year(fee, _bought(1)).advice, contains('Don’t spend extra'));
      expect(_year(CardFee(target: _five, startsOn: _start, fee: taka(5000)), _bought(1)).advice, contains('a year'));
    });

    test('of two ways, the closest one', () {
      final fee = CardFee(target: _five, second: FeeTarget(FeeCount.spending, taka(400)), startsOn: _start);
      expect(_year(fee, _bought(2)).title, '৳200 of ৳400 spent');
      expect(_year(fee, _bought(4)).isReached, isTrue);
    });

    test('points come from the person', () {
      final fee = CardFee(target: const FeeTarget(FeeCount.points, 5000, correction: 5000), startsOn: _start);
      expect(_year(fee, _bought(3)).title, 'Enough points');
      expect(_year(fee, []).note, 'Points ready to redeem');
      expect(_year(fee.copyWith(isRedeemed: true), []).note, isNull);
    });
  });

  group('the count the person types', () {
    final money = _money(CardFee(target: _five, startsOn: _start, isUnsure: true), _bought(2));
    MyMoney typed(int have) => money.withFeeCount(money.accounts.first, have);
    int have(MyMoney m) => m.feeYearOf(m.accounts.first)!.have(m.feeYearOf(m.accounts.first)!.fee.target!);

    test('is what shows, and new purchases add to it', () {
      expect(have(typed(4)), 4);
      expect(have(typed(0)), 0);
      expect(have(typed(4).withEntryOnly(_buy('new', _today))), 5);
    });

    test('stays when the date changes', () {
      final four = typed(4);
      expect(have(four.withFeeDate(four.accounts.first, day(2026, 12, 20))), 4);
      expect(have(four.withFeeDate(four.accounts.first, null)), 4);
    });
  });

  group('a new year', () {
    test('starts the count again on the day after', () {
      final fee = CardFee(target: _five.withCorrection(3), startsOn: _start, isWaived: true);
      final entries = [..._bought(2), _buy('new', day(2027, 7, 2))];
      expect(_year(fee, entries, today: day(2027, 6, 30)).title, 'Fee waived');
      final next = _year(fee, entries, today: day(2027, 7, 3));
      expect(next.title, '1 of 5 purchases');
      expect(next.fee.endsOn, day(2028, 6, 30));
      expect(next.shouldReverse, isFalse);
    });

    test('goes on for years when the app wasn’t opened', () {
      final fee = CardFee(target: _five, startsOn: day(2020, 2, 29));
      expect(_year(fee, []).fee.endsOn, day(2027, 2, 28));
    });

    test('begins with the charge, and says so when the target was reached', () {
      final fee = CardFee(target: _five, startsOn: day(2025, 12, 31));
      final charge = _buy('fee', day(2026, 12, 18), amount: 3450, fee: Fee.yearly);
      final wrong = _year(fee, [..._bought(5), charge]);
      expect(wrong.shouldReverse, isTrue);
      expect(wrong.note, 'Fee charged, ask the bank');
      expect(wrong.title, '0 of 5 purchases');
      expect(wrong.fee.endsOn, day(2027, 12, 18));

      final right = _year(fee, [..._bought(2), charge]);
      expect(right.shouldReverse, isFalse);
      expect(right.note, isNull);
    });

    test('a fee on a card without one is a question', () {
      final year = _year(const CardFee(), [_buy('fee', _today, amount: 5000, fee: Fee.yearly)]);
      expect(year.title, 'Has your deal ended?');
      expect(_year(const CardFee(), []).title, 'You don’t pay a fee');
    });
  });

  test('the year a month belongs to', () {
    expect(yearEndingIn(6, today: _today), day(2026, 6, 30));
    expect(yearEndingIn(12, today: _today), day(2025, 12, 31));
    expect(yearEndingIn(2, today: day(2028, 1, 5)), day(2027, 2, 28));
  });

  group('a locked bill', () {
    test('is no bill until it is typed', () {
      final money = _withCard('EBL card', (c) => c.withLockedBill(_today));
      final before = december.waitingInInbox;
      expect(money.waitingInInbox, before + 1);
      expect(money.comingUp.any((c) => c.name == 'EBL card bill'), isFalse);
      final typed = money.withTypedBill('EBL card', taka(8000), day(2027, 1, 12));
      expect(typed.waitingInInbox, before);
      expect(typed.accountCalled('EBL card')!.toPay, taka(8000));
      expect(typed.accountCalled('EBL card')!.fee, isNotNull);
      final skipped = money.withBillSkipped('EBL card');
      expect(skipped.waitingInInbox, before);
      expect(skipped.accountCalled('EBL card')!.detail(_today), 'Bill skipped');
    });

    testWidgets('is typed in from Inbox', (tester) async {
      await openApp(tester, data: _withCard('EBL card', (c) => c.withLockedBill(_today)));
      await tap(tester, RegExp('^Inbox'));
      expect(find.text('Your EBL card bill is here. How much is it?'), findsOneWidget);
      await tap(tester, RegExp('See why'));
      expect(find.text('Your full card number or PIN'), findsOneWidget);
      await tap(tester, 'Close');
      await tap(tester, 'Type the amount');
      await _type(tester, '8000');
      await tester.tap(button('Day 12'));
      await tester.pumpAndSettle();
      expect(find.text('Bill saved'), findsOneWidget);
      await tester.tap(button('Back'));
      await tester.pumpAndSettle();
      await _openCard(tester, 'EBL card');
      expect(find.text('Pay by 12 January'), findsOneWidget);
      expect(find.text('You typed it'), findsOneWidget);
    });
  });

  testWidgets('a new rule: how, how many, when, and how many so far', (tester) async {
    await openApp(tester, data: _withCard('EBL card', (c) => c.withFee(null)));
    await _openCard(tester, 'EBL card');
    await scrollTo(tester, button(RegExp('^Can this fee be waived')));
    await tap(tester, RegExp('^Can this fee be waived'));
    await tap(tester, 'Number of purchases');
    await _type(tester, '24');
    await tap(tester, 'June');
    expect(find.text('Purchases so far this year'), findsOneWidget);
    await _type(tester, '13');
    await scrollTo(tester, find.text('13 of 24 purchases'));
    expect(find.text('11 more by 30 June'), findsOneWidget);
  });

  testWidgets('a rule can be changed and stopped', (tester) async {
    await openApp(tester);
    await _openCard(tester, 'EBL card');
    await scrollTo(tester, button(RegExp('^Your rule')));
    await tap(tester, RegExp('^Your rule'));
    await tap(tester, RegExp('^The fee'));
    await tap(tester, 'Erase');
    await _type(tester, '5');
    expect(find.text('৳3,005 a year'), findsOneWidget);
    await tap(tester, RegExp('^Second way'));
    await tap(tester, 'Amount spent');
    await _type(tester, '90000');
    await _type(tester, '1000');
    expect(find.text('৳90,000. Either one is enough.'), findsOneWidget);
    // The notice at the bottom has to go first.
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    await scrollTo(tester, button('Stop tracking this fee'));
    await tap(tester, 'Stop tracking this fee');
    await scrollTo(tester, button(RegExp('^Can this fee be waived')));
  });

  testWidgets('one purchase can be left out', (tester) async {
    await openApp(tester);
    await _openCard(tester, 'EBL card');
    await scrollTo(tester, button(RegExp('^What counts')));
    await tap(tester, RegExp('^What counts'));
    final before = december.feeYearOf(december.accountCalled('EBL card')!)!;
    final count = before.have(before.fee.target!);
    expect(find.text('$count purchases'), findsOneWidget);
    await tester.tap(button(RegExp('^${before.purchases.first.name}')).first);
    await tester.pumpAndSettle();
    expect(find.text('${count - 1} purchases'), findsOneWidget);
    expect(find.text('Left out of the count'), findsOneWidget);
  });

  testWidgets('a fee the bank takes back is no longer spending', (tester) async {
    final charge = _buy('Annual fee', _today, amount: 3450, account: 'EBL card', fee: Fee.yearly);
    final money = _withCard(
      'EBL card',
      (c) => c.withFee(CardFee(target: const FeeTarget(FeeCount.purchases, 2), startsOn: day(2025, 12, 31))),
    ).withEntryOnly(charge);
    await openApp(tester, data: money);
    await _openCard(tester, 'EBL card');
    await scrollTo(tester, button('It was reversed'));
    await tap(tester, 'It was reversed');
    expect(find.text('The bank took it back, so it isn’t spending'), findsOneWidget);
  });

  for (final (size, scale) in [(const Size(320, 700), 1.0), (const Size(390, 844), 2.0)]) {
    testWidgets('fits ${size.width.round()} wide with text $scale times as large', (tester) async {
      await openApp(tester, look: LookName.bold, size: size, textScale: scale);
      await _openCard(tester, 'BRAC card');
      await scrollTo(tester, button(RegExp('^What counts')));
      await tap(tester, RegExp('^What counts'));
      await tester.tap(button('Back'));
      await tester.pumpAndSettle();
      await tap(tester, RegExp('^Your rule'));
      await tap(tester, RegExp('^Fee is charged'));
      await tap(tester, 'June');
      await scrollTo(tester, button('Stop tracking this fee'));
    });
  }
}
