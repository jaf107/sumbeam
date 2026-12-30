import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/loading/read_money.dart';
import 'package:sumbeam/loading/rows.dart';
import 'package:sumbeam/look/looks.dart';
import 'package:sumbeam/money/account.dart';
import 'package:sumbeam/money/card_fee.dart';
import 'package:sumbeam/money/days.dart';
import 'package:sumbeam/money/entry.dart';
import 'package:sumbeam/money/my_money.dart';
import 'package:sumbeam/money/source.dart';
import 'package:sumbeam/settings/settings.dart';

Row _account(String id, String name, String type, {String status = 'open'}) => {
  'id': id,
  'name': name,
  'type': type,
  'status': status,
  'islamic': false,
};

Row _entry(String id, String kind, {String? from, String? to, int amount = 10000, Row more = const {}}) => {
  'id': id,
  'kind': kind,
  'from_account': from,
  'to_account': to,
  'amount_minor': amount,
  'currency': 'BDT',
  'happened_at': '2026-12-10T08:00:00Z',
  'party': 'Shop',
  'source': 'message',
  ...more,
};

Row _cameBy(String entry, String channel, {String at = '2026-12-10T08:00:00Z'}) => {
  'entry_id': entry,
  'messages': {'channel': channel, 'received_at': at},
};

MyMoney _read(Map<String, List<Row>> tables, {Row? gmail, List<Row> signIns = const []}) => readMoney(
  Tables(
    {
      'accounts': [
        _account('bank', 'Bank', 'bank'),
        _account('card', 'Card', 'card'),
        _account('cash', 'Cash', 'cash'),
        _account('old', 'Old bank', 'bank', status: 'removed'),
      ],
      ...tables,
    },
    gmail: gmail,
    signIns: signIns,
  ),
  today: day(2026, 12, 25),
);

Entry _one(Row entry, [Map<String, List<Row>> tables = const {}]) => _read({
  'shown_entries': [entry],
  ...tables,
}).entries.single;

void main() {
  test('someone new has accounts without amounts, and nothing breaks', () {
    final money = _read({});
    expect(money.accounts.map((a) => (a.name, a.amount)), [('Bank', null), ('Card', null), ('Cash', null)]);
    expect([...money.entries, ...money.sources], isEmpty);
    expect(money.settings.isHalal, isFalse);
  });

  test('an account shows what it holds and what keeps it up to date', () {
    final money = _read({
      'account_amounts': [
        {'account_id': 'bank', 'amount_minor': 500000, 'was_corrected': true},
        {'account_id': 'cash', 'amount_minor': 40000, 'typed_at': '2026-12-19T20:00:00Z', 'was_corrected': false},
      ],
      'shown_entries': [_entry('a', 'spend', from: 'bank')],
      'entry_messages': [_cameBy('a', 'email'), _cameBy('a', 'sms', at: '2026-12-10T09:00:00Z')],
    });
    final [bank, _, cash] = money.accounts;
    expect((bank.amount, bank.wasCorrected, bank.updatedBy), (500000, true, UpdatedBy.sms));
    // 2 am on the 20th in Dhaka.
    expect((cash.amount, cash.countedOn), (40000, day(2026, 12, 20)));
  });

  test('moves between own accounts and card bills are never spending or income', () {
    for (final kind in ['transfer', 'card_payment', 'cash_withdrawal']) {
      final entry = _one(_entry('a', kind, from: 'bank', to: 'card'));
      expect((entry.kind, entry.account, entry.toAccount), (EntryKind.moved, 'Bank', 'Card'), reason: kind);
    }
    expect(_one({..._entry('a', 'transfer', from: 'bank', to: 'card'), 'party': null}).name, 'Card bill');
    expect(_one({..._entry('a', 'transfer', from: 'card', to: 'bank'), 'party': null}).name, 'Move to Bank');
    // Taka moved into the same card's dollar part (CC20).
    expect(_one({..._entry('a', 'transfer', from: 'card', to: 'card'), 'party': null}).name, 'To dollar part');
    expect(_one(_entry('a', 'money_in', to: 'bank')).kind, EntryKind.income);
    expect(_one(_entry('a', 'spend', from: 'card')).kind, EntryKind.spent);
  });

  test('an entry of a removed account keeps that account’s name', () {
    expect(_one(_entry('a', 'spend', from: 'old')).account, 'Old bank');
  });

  test('foreign money counts with its cost in taka, and waits until that is known', () {
    expect(_one(_entry('a', 'spend', from: 'card', more: {'currency': 'USD', 'taka_minor': 244000})).amount, 244000);
    final waiting = _read({
      'shown_entries': [
        _entry('a', 'spend', from: 'card', more: {'currency': 'USD'}),
      ],
    });
    expect(waiting.entries, isEmpty);
  });

  test('the category is the person’s own choice first, then the shop’s', () {
    final sorted = {
      'categories': [
        <String, Object?>{'id': 'f', 'name': 'Food', 'hidden': false},
        <String, Object?>{'id': 'p', 'name': 'Pets', 'hidden': false},
      ],
      'shops': [
        <String, Object?>{'name': 'SHOP', 'category_id': 'f'},
      ],
    };
    final entry = _entry('a', 'spend', from: 'card');
    expect(_one(entry).category, 'Not sorted');
    expect(_one(entry, sorted).category, 'Food');
    final own = {
      ...sorted,
      'entry_categories': [
        <String, Object?>{'entry_id': 'a', 'category_id': 'p'},
      ],
    };
    expect(_one(entry, own).category, 'Pets');
    final money = _read({
      'shown_entries': [entry],
      ...sorted,
    });
    expect(money.learned, {'Shop': 'Food'});
    expect(money.settings.ownCategories, ['Pets']);
  });

  test('interest, fees and money paid back come through', () {
    final interest = _one(_entry('a', 'money_in', to: 'bank', more: {'label': 'interest', 'party': null}));
    expect((interest.interest, interest.name), (Interest.added, 'Bank interest'));
    expect(_one(_entry('a', 'spend', from: 'card', more: {'label': 'yearly_fee'})).fee, Fee.yearly);
    expect(_one(_entry('a', 'spend', from: 'card', more: {'paid_back_minor': 4000})).amount, 6000);
    final given = _one(_entry('a', 'spend', from: 'bank', more: {'label': 'interest_given'}));
    expect((given.kind, given.interest), (EntryKind.moved, Interest.givenAway));
  });

  test('a card’s bill counts what was paid since it came, and a locked one waits', () {
    final bill = <String, Object?>{
      'card_id': 'card',
      'currency': 'BDT',
      'billed_on': '2026-12-05',
      'due_on': '2026-12-20',
      'amount_minor': 30000,
      'skipped': false,
    };
    final amounts = [
      <String, Object?>{'account_id': 'card', 'amount_minor': 25000},
    ];
    final paid = _read({
      'card_bills': [bill],
      'account_amounts': amounts,
      'shown_entries': [_entry('a', 'card_payment', from: 'bank', to: 'card')],
    }).accountCalled('Card')!;
    expect((paid.bill!.paid, paid.toPay, paid.bill!.dueOn), (10000, 20000, day(2026, 12, 20)));
    final locked = _read({
      'card_bills': [
        {...bill, 'amount_minor': null},
      ],
      'account_amounts': amounts,
    }).accountCalled('Card')!;
    expect((locked.lockedBillOn, locked.bill, locked.toPay), (day(2026, 12, 5), null, 0));
  });

  test('a card’s fee rule has its two ways and this year’s state', () {
    final fee = _read({
      'card_fee_rules': [
        {'card_id': 'card', 'target': 'purchases', 'needed': 24, 'count_correction': 6},
        {'card_id': 'card', 'target': 'amount', 'needed': 15000000, 'count_correction': 0},
      ],
      'card_fee_years': [
        {'card_id': 'card', 'starts_on': '2026-03-31', 'fee_minor': 500000, 'must_ask': true, 'also_cards': <String>[]},
      ],
    }).accountCalled('Card')!.fee!;
    expect((fee.target!.by, fee.target!.correction, fee.second!.by), (FeeCount.purchases, 6, FeeCount.spending));
    expect((fee.startsOn, fee.fee, fee.mustAsk), (day(2026, 3, 31), 500000, true));
    final none = _read({
      'card_fee_rules': [
        {'card_id': 'card', 'target': 'no_fee'},
      ],
    });
    expect(none.accountCalled('Card')!.fee!.hasNoFee, isTrue);
  });

  test('an investment adds up what went in, came back and what it is worth', () {
    Row move(String type, int amount, String on, [String? entry]) => {
      'investment_id': 'i',
      'type': type,
      'amount_minor': amount,
      'moved_on': on,
      'entry_id': entry,
    };
    final fund = <String, Object?>{
      'id': 'i',
      'name': 'Fund',
      'put_in_minor': 10000,
      'came_back_minor': 2000,
      'kind': 'monthly',
      'monthly_minor': 5000,
      'monthly_day': 1,
    };
    final moves = [move('came_back', 2000, '2026-12-02'), move('put_in', 10000, '2026-12-01', 'a')];
    final money = _read({
      'investments': [fund],
      'investment_moves': moves,
      'investment_values': [
        {'investment_id': 'i', 'checked_on': '2026-12-20', 'amount_minor': 9000},
        {'investment_id': 'i', 'checked_on': '2026-11-20', 'amount_minor': 7000},
      ],
      'shown_entries': [_entry('a', 'transfer_out', from: 'bank')],
    });
    final open = money.investments.single;
    expect((open.putIn, open.partsBack, open.worth, open.payments.single.$2), (8000, 2000, 9000, 10000));
    expect((money.entries.single.kind, money.entries.single.toAccount), (EntryKind.moved, 'Fund'));
    final over = _read({
      'investments': [
        {...fund, 'finished_at': '2026-12-24T00:00:00Z'},
      ],
      'investment_moves': moves,
    }).investments.single;
    expect((over.putIn, over.paidOut, over.value), (10000, 2000, 0));
  });

  test('bills and the salary come back with their days', () {
    final money = _read({
      'expected': [
        {
          'name': 'House rent',
          'direction': 'out',
          'amount_minor': 1800000,
          'day_of_month': 1,
          'done_until': '2026-12-01',
          'created_at': '2026-11-01T00:00:00Z',
        },
        {
          'name': 'Pay',
          'direction': 'in',
          'type': 'salary',
          'repeats': 'monthly',
          'day_of_month': 5,
          'next_on': '2027-01-05',
          'account_id': null,
        },
      ],
    });
    expect(money.bills.single.nextOn, day(2027, 1, 1));
    final salary = money.expected.single;
    expect((salary.isSalary, salary.when!.day, salary.into), (true, day(2027, 1, 5), 'Bank'));
  });

  test('settings come back, and a value this version doesn’t know falls back', () {
    final settings = _read(
      {
        'settings': [
          {
            'theme': 'bold',
            'light_or_dark': 'dark',
            'own_colours': {
              'bold': {'main': 10, 'income': 20.5, 'spending': 30},
              'from a newer app': {'main': 1},
            },
            'notices': ['week', 'something new'],
            'summary_time': '21:30:00',
            'money_style': 'halal',
            'not_monthly': ['Gym'],
          },
        ],
      },
      signIns: [
        {
          'provider': 'email',
          'identity_data': {'email': 'you@example.com'},
        },
        {'provider': 'something'},
      ],
    ).settings;
    expect((settings.look, settings.lightOrDark, settings.isHalal), (LookName.bold, LightOrDark.dark, true));
    expect((settings.ownColours.keys.single, settings.ownColours[LookName.bold]!.income), (LookName.bold, 20.5));
    expect((settings.notices.single, settings.asksAt), (NoticeAbout.week, '9:30 pm'));
    expect(settings.signIns, {SignIn.email: 'you@example.com'});
  });

  test('Gmail that stopped says since when', () {
    final money = _read(
      {
        'shown_entries': [_entry('a', 'spend', from: 'card')],
        'entry_messages': [_cameBy('a', 'email')],
      },
      gmail: {'last_error': 'reconnect'},
    );
    final gmail = money.sourceOf(SourceKind.gmail);
    expect((gmail.state, gmail.since, gmail.found.single), (SourceState.stopped, '10 December', ('Card', 1)));
    expect(money.problem, gmail);
  });
}
