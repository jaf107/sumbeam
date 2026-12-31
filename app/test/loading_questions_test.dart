import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/loading/read_money.dart';
import 'package:sumbeam/loading/rows.dart';
import 'package:sumbeam/money/account.dart';
import 'package:sumbeam/money/changes.dart';
import 'package:sumbeam/money/days.dart';
import 'package:sumbeam/money/entry.dart';
import 'package:sumbeam/money/my_money.dart';
import 'package:sumbeam/money/question.dart';

Row _entry(
  String id,
  String kind, {
  String? from,
  String? to,
  int amount = 50000,
  String at = '10',
  Row more = const {},
}) => {
  'id': id,
  'key': 'key-$id',
  'kind': kind,
  'from_account': from,
  'to_account': to,
  'amount_minor': amount,
  'currency': 'BDT',
  'happened_at': '2026-12-${at}T08:00:00Z',
  'party': 'Shop $id',
  'source': 'message',
  ...more,
};

/// One question of the server, with the entries it may be about. The shops are sorted, so nothing is asked about them.
MyMoney _ask(String type, Row detail, List<Row> entries) => readMoney(
  Tables({
    'accounts': [
      for (final (id, name, kind) in [
        ('bank', 'Bank', 'bank'),
        ('other', 'Other bank', 'bank'),
        ('card', 'Card', 'card'),
      ])
        {'id': id, 'name': name, 'type': kind, 'status': 'open'},
    ],
    'shown_entries': entries,
    'categories': [
      {'id': 'f', 'name': 'Food'},
    ],
    'shops': [
      for (final row in entries) {'name': (row['party']! as String).toUpperCase(), 'category_id': 'f'},
    ],
    'questions': [
      {'id': 'q', 'key': 'k', 'type': type, 'detail': detail},
    ],
  }),
  today: day(2026, 12, 25),
);

MyMoney _answer(MyMoney money, int which, {String? category}) {
  final question = money.questions.single;
  final answer = question.answers[which];
  return money.withAnswer(question.id, category == null ? answer : answer.withCategory(category));
}

List<(String, EntryKind)> _kinds(MyMoney money) => [for (final e in money.entries) (e.id, e.kind)];

void main() {
  final two = [_entry('a', 'spend', from: 'card'), _entry('b', 'spend', from: 'card')];

  test('a possible duplicate stays out until the person says there were two', () {
    final money = _ask('possible_duplicate', {
      'entries': ['key-a', 'key-b'],
    }, two);
    expect(_kinds(money), [('a', EntryKind.spent)]);
    expect(money.waitingText, '৳500');
    expect(_answer(money, 0).entries, hasLength(2));
    expect(_answer(money, 1).entries, hasLength(1));
  });

  test('a second receipt from a shop: "Just one" keeps the newer amount, "Two payments" keeps both', () {
    // The ledger puts the newer receipt first, so the older one is held until the person answers.
    final money = _ask(
      'possible_duplicate',
      {
        'entries': ['key-new', 'key-old'],
      },
      [_entry('old', 'spend', from: 'card', amount: 30000), _entry('new', 'spend', from: 'card', amount: 35000)],
    );
    expect([for (final e in money.entries) e.amount], [35000]);
    expect([for (final e in _answer(money, 1).entries) e.amount], [35000]);
    expect([for (final e in _answer(money, 0).entries) e.amount]..sort(), [30000, 35000]);
  });

  test('a move between own accounts becomes one entry, or two when it wasn’t one', () {
    final money = _ask(
      'possible_transfer',
      {
        'entries': ['key-a', 'key-b'],
      },
      [_entry('a', 'transfer_out', from: 'bank'), _entry('b', 'transfer_in', to: 'other')],
    );
    expect(money.entries, isEmpty);
    final moved = _answer(money, 0).entries.single;
    expect((moved.id, moved.kind, moved.account, moved.toAccount), ('a', EntryKind.moved, 'Bank', 'Other bank'));
    final apart = _answer(money, 1, category: 'Family');
    expect(_kinds(apart), [('a', EntryKind.spent), ('b', EntryKind.income)]);
    expect(apart.entries.map((e) => e.category), ['Family', 'Income']);
  });

  test('a payment that failed is spending only when the person says so', () {
    final money = _ask(
      'possible_reversal',
      {
        'entries': ['key-a'],
      },
      [two.first],
    );
    expect(_answer(money, 0).entries, isEmpty);
    expect(_kinds(_answer(money, 1)), [('a', EntryKind.spent)]);
  });

  test('a friend’s share comes off the purchase and is no income', () {
    final money = _ask(
      'possible_payback',
      {
        'entry': 'key-b',
        'purchases': ['key-a'],
      },
      [two.first, _entry('b', 'transfer_in', to: 'bank', amount: 20000, at: '11')],
    );
    final shared = _answer(money, 0).entries.single;
    expect((shared.id, shared.amount), ('a', 30000));
    expect(_kinds(_answer(money, 1)), [('a', EntryKind.spent), ('b', EntryKind.income)]);
  });

  test('a refund comes off its purchase and is no income', () {
    final money = _ask(
      'possible_payback',
      {
        'entry': 'key-b',
        'purchases': ['key-a'],
      },
      [two.first, _entry('b', 'refund', to: 'card', amount: 20000, at: '11')],
    );
    expect(money.questions.single.title, 'Did Shop a give this back?');
    final left = _answer(money, 0).entries.single;
    expect((left.id, left.amount), ('a', 30000));
  });

  test('money that left without a message is asked about, and rises are never called income by themselves', () {
    Row gap(int minor) => {
      'account': 'bank',
      'currency': 'BDT',
      'minor': minor,
      'after': DateTime.utc(2026, 12, 8).millisecondsSinceEpoch,
      'before': DateTime.utc(2026, 12, 10).millisecondsSinceEpoch,
    };
    final left = _ask('missing_money', gap(-64000), []);
    expect((left.questions.single.title, left.questions.single.amount), ('Where did it go?', '−৳640'));
    expect(left.noteFor(left.accounts.first), '৳640 not explained yet');
    final spent = _answer(left, 0).entries.single;
    expect((spent.category, spent.source, spent.amount), ('Food', EntrySource.noMessage, 64000));
    final came = _ask('missing_money', gap(64000), []);
    expect(_answer(came, 0).entries.single.kind, EntryKind.income);
  });

  test('a new account is added only after a yes, with a name of its own', () {
    final money = _ask('new_account', {
      'tail': '3333',
      'sender': 'alerts@bank.example',
      'messages': 3,
      'name': 'Card',
      'isCard': true,
    }, []);
    final added = _answer(money, 0).accounts.last;
    expect((added.name, added.kind, added.amount), ('Card 3333', AccountKind.card, null));
    expect(_answer(money, 0).withoutAnswer('q').accounts, hasLength(3));
    expect(_answer(money, 1).accounts, hasLength(3));
  });

  test('two new accounts from one bank both show their digits, so they can be told apart', () {
    Row found(String id, String tail) => {
      'id': id,
      'type': 'new_account',
      'detail': {'tail': tail, 'sender': 'alerts@bank.example', 'messages': 3, 'name': 'Sample card', 'isCard': true},
    };
    final money = readMoney(
      Tables({
        'questions': [found('a', '3333'), found('b', '4444')],
      }),
      today: day(2026, 12, 26),
    );
    final accounts = [for (final question in money.questions) question.answers.first.account!];
    expect(accounts.map((a) => a.name), ['Sample card 3333', 'Sample card 4444']);
    expect(accounts.first.endingText, 'Ending 3333');
  });

  test('an unclear message asks for the amount', () {
    final money = _ask('unclear', {
      'channel': 'sms',
      'sender': 'BANK',
      'at': '2026-12-22T08:00:00Z',
      'account': 'bank',
    }, []);
    final question = money.questions.single;
    expect((question.answers.first.needs, question.waiting), (Needs.amount, null));
    final typed = money.withAnswer('q', question.answers.first.withAmount(7000)).entries.single;
    expect((typed.amount, typed.account, typed.day), (7000, 'Bank', day(2026, 12, 22)));
  });

  test('a receipt paid in cash counts once the person says yes, sorted by what the shop sells', () {
    final money = readMoney(
      Tables({
        'accounts': [
          {'id': 'cash', 'name': 'Pocket', 'type': 'cash', 'status': 'open'},
        ],
        'shown_entries': [
          _entry('a', 'spend', from: 'cash', more: {'party': 'Sample Parking'}),
        ],
        'questions': [
          {
            'id': 'q',
            'key': 'k',
            'type': 'check_reading',
            'detail': {
              'entries': ['key-a'],
            },
          },
        ],
      }),
      today: day(2026, 12, 25),
    );
    expect(money.entries, isEmpty);
    expect(money.questions.single.title, 'Did you pay this in cash?');
    final paid = _answer(money, 0).entries.single;
    expect((paid.account, paid.category, paid.amount), ('Pocket', 'Transport', 50000));
    expect(_answer(money, 1).entries, isEmpty);
  });

  test('cash paid in under a name: "Me, from my cash" keeps the move, "Someone else" makes it money in', () {
    final money = readMoney(
      Tables({
        'accounts': [
          {'id': 'cash', 'name': 'Pocket', 'type': 'cash', 'status': 'open'},
          {'id': 'bank', 'name': 'Bank', 'type': 'bank', 'status': 'open'},
        ],
        'shown_entries': [
          _entry('a', 'transfer', from: 'cash', to: 'bank', more: {'party': null}),
        ],
        'questions': [
          {
            'id': 'q',
            'key': 'k',
            'type': 'check_reading',
            'detail': {
              'entries': ['key-a'],
              'why': 'Who paid in this cash?',
              'paidInBy': 'SAMPLE PERSON',
            },
          },
        ],
      }),
      today: day(2026, 12, 25),
    );
    final question = money.questions.single;
    expect(question.title, 'Who paid in this cash?');
    expect([for (final a in question.answers) a.name], ['Me, from my cash', 'Someone else']);
    final mine = _answer(money, 0).entries.single;
    expect((mine.kind, mine.account, mine.toAccount), (EntryKind.moved, 'Pocket', 'Bank'));
    final theirs = _answer(money, 1).entries.single;
    expect(
      (theirs.kind, theirs.account, theirs.name, theirs.amount),
      (EntryKind.income, 'Bank', 'SAMPLE PERSON', 50000),
    );
  });

  test('a question about an entry the app can’t show waits', () {
    final foreign = _entry('b', 'spend', from: 'card', more: {'currency': 'USD'});
    final money = _ask(
      'possible_duplicate',
      {
        'entries': ['key-a', 'key-b'],
      },
      [two.first, foreign],
    );
    expect(money.questions, isEmpty);
    expect(money.entries, hasLength(1));
  });

  Tables shops(int count) => Tables({
    'accounts': [
      {'id': 'card', 'name': 'Card', 'type': 'card', 'status': 'open'},
    ],
    'shown_entries': [for (var i = 1; i <= count; i++) _entry('$i', 'spend', from: 'card', amount: i * 1000)],
    'shops': [
      {'name': 'SHOP $count', 'category_id': null},
    ],
  });

  test('more than five unknown shops wait for "Pick categories", and none is asked in the Inbox', () {
    final money = readMoney(shops(7), today: day(2026, 12, 25));
    expect(money.questions, isEmpty);
    expect(money.entries, hasLength(7));
  });

  test('five unknown shops or fewer are each asked, the biggest first, never one asked about before', () {
    final money = readMoney(shops(6), today: day(2026, 12, 25));
    expect(money.questions.map((q) => q.title), [for (var i = 5; i > 0; i--) 'What was Shop $i?']);
  });

  test('a shop that got its category on "Pick categories" has no question left', () {
    final money = readMoney(shops(4), today: day(2026, 12, 25));
    expect(money.openQuestions, hasLength(3));
    final after = money.withShopsSorted({for (final shop in money.unsortedShops) shop: 'Food'});
    expect(after.openQuestions, isEmpty);
    expect(after.unsortedShops, isEmpty);
  });

  /// The balance changed between the 8th and the 10th.
  Row gap(String account, int minor, {List<String> related = const []}) => {
    'account': account,
    'currency': 'BDT',
    'minor': minor,
    'after': DateTime.utc(2026, 12, 8).millisecondsSinceEpoch,
    'before': DateTime.utc(2026, 12, 10).millisecondsSinceEpoch,
    'related': related,
  };

  test('a card that went up by what a bank sent asks about its bill, and Yes makes the payment a move', () {
    final money = _ask('missing_money', gap('card', 50000, related: ['key-a']), [
      _entry('a', 'spend', from: 'bank', at: '09'),
    ]);
    final question = money.questions.single;
    expect((question.title, question.why), ('Did you pay your card bill?', 'Same amount'));
    final paid = _answer(money, 0).entries.single;
    expect((paid.id, paid.kind, paid.account, paid.toAccount), ('a', EntryKind.moved, 'Bank', 'Card'));
    expect(_answer(money, 0).withoutAnswer('q').entries.single.kind, EntryKind.spent);
    expect(_kinds(_answer(money, 1, category: 'Food')), [('a', EntryKind.spent)]);
  });

  test('a card that went up is never income, and a refund comes off the purchase the person picks', () {
    final money = _ask('missing_money', gap('card', 20000), [_entry('a', 'spend', from: 'card', at: '07')]);
    final [refund, bill, other] = money.questions.single.answers;
    expect(refund.needs, Needs.option);
    expect(refund.options.map((o) => o.name), ['Shop a', 'Not here']);
    final left = money.withAnswer('q', refund.options.first).entries.single;
    expect((left.amount, left.paidBack), (30000, 20000));
    for (final answer in [refund.options.last, bill, other]) {
      expect(_kinds(money.withAnswer('q', answer)), [('a', EntryKind.spent)], reason: answer.name);
    }
  });

  test('money that comes in like last month’s salary offers the same kind first', () {
    final before = _entry(
      'a',
      'money_in',
      to: 'bank',
      more: {'party': 'Tuition', 'happened_at': '2026-11-10T08:00:00Z'},
    );
    final question = _ask('missing_money', gap('bank', 50000), [before]).questions.single;
    expect((question.why, question.answers.first.name), ('Same as last month', 'Tuition'));
  });

  test('people who pay their share take it off the bill, and one of them can be left out', () {
    final money = _ask(
      'shared_payment',
      {
        'purchase': 'key-a',
        'parts': ['key-b', 'key-c'],
      },
      [
        two.first,
        _entry('b', 'transfer_in', to: 'bank', amount: 10000, at: '11'),
        _entry('c', 'transfer_in', to: 'bank', amount: 15000, at: '12'),
      ],
    );
    expect((money.questions.single.amount, money.questions.single.when), ('+৳250', '12 Dec'));
    final shared = _answer(money, 0).entries.single;
    expect((shared.id, shared.amount, shared.paidBack), ('a', 25000, 25000));
    expect(_kinds(_answer(money, 1)), [('a', EntryKind.spent), ('b', EntryKind.income), ('c', EntryKind.income)]);
    final question = money.questions.single;
    final without = money.withAnswer('q', question.answers.first.without([question.parts.last]));
    expect(without.entries.firstWhere((e) => e.id == 'a').amount, 40000);
    expect(without.entries.firstWhere((e) => e.id == 'c').kind, EntryKind.income);
  });

  test('a purchase in dollars counts in taka, and says so when the amount is only near', () {
    final money = _ask('none', {}, [
      _entry(
        'a',
        'spend',
        from: 'card',
        amount: 2000,
        more: {'currency': 'USD', 'taka_minor': 246000, 'taka_is_rough': true},
      ),
    ]);
    final entry = money.entries.single;
    expect((entry.amount, entry.amountText, entry.foreign!.text), (246000, '~৳2,460', r'US$20'));
  });

  test('a purchase on a closed card counts, and "Yes, open again" opens it, which Undo takes back', () {
    MyMoney read(String status) => readMoney(
      Tables({
        'accounts': [
          {'id': 'card', 'name': 'Card', 'type': 'card', 'status': status, 'status_at': '2026-12-20T10:00:00Z'},
        ],
        'shown_entries': [_entry('a', 'spend', from: 'card', at: '22')],
        'questions': [
          {
            'id': 'q',
            'key': 'k',
            'type': 'card_closed',
            'detail': {'account': 'card', 'entry': 'key-a'},
          },
        ],
      }),
      today: day(2026, 12, 25),
    );
    final money = read('closed');
    expect(money.accounts.single.closedOn, day(2026, 12, 20));
    expect(money.entries.single.id, 'a');
    final question = money.questions.singleWhere((q) => q.id == 'q');
    expect(question.title, 'Is this card open again?');
    expect(question.amount, '৳500');
    expect([for (final f in question.facts) f.$2], ['Shop a', '22 December']);
    expect([for (final a in question.answers) a.name], ['Yes, open again', 'No, still closed']);
    final opened = money.withAnswer('q', question.answers.first);
    expect(opened.accounts.single.isClosed, isFalse);
    expect(opened.withoutAnswer('q').accounts.single.closedOn, day(2026, 12, 20));
    expect(money.withAnswer('q', question.answers.last).accounts.single.closedOn, day(2026, 12, 20));
    // Once the card is open, there is nothing to ask.
    expect(read('open').questions.where((q) => q.id == 'q'), isEmpty);
  });

  test('two close shop names: one question with both names, and neither answer holds money (C31)', () {
    final money = _ask('same_shop', {
      'keep': 'SAMPLE CAFE',
      'names': [
        {'name': 'SAMPLE CAFE GULSHAN', 'payments': 6, 'last': '2026-12-02T08:00:00Z'},
        {'name': 'SAMPLE CAFE 12', 'payments': 1, 'last': '2026-11-14T08:00:00Z'},
      ],
    }, two);
    final question = money.questions.single;
    expect(
      (question.title, question.short, question.when),
      ('Are these one shop?', 'One shop?', 'Sample Cafe Gulshan and 1 more'),
    );
    expect(
      [for (final s in question.related) '${s.name}: ${s.detail}'],
      ['Sample Cafe Gulshan: 6 payments · last 2 Dec', 'Sample Cafe 12: 1 payment · 14 Nov'],
    );
    expect(
      [for (final a in question.answers) (a.name, a.done, a.joinsShops)],
      [('Same shop', 'Now Sample Cafe', true), ('Different shops', 'Kept apart', true)],
    );
    expect(_answer(money, 0).entries, hasLength(2));
  });
}
