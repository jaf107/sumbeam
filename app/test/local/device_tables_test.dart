import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/local/clean_up_on_device.dart';
import 'package:sumbeam/local/device_rest.dart';
import 'package:sumbeam/local/device_tables.dart';
import 'package:sumbeam/local/save_on_device.dart';
import 'package:sumbeam/local/views.dart';

const person = '00000000-0000-4000-8000-00000000000a';

DeviceTables fresh() => DeviceTables(person: person, clock: () => DateTime.utc(2026, 12, 12));

Map<String, Object?> change(String what, String table, Map<String, Object?> row) => {
  'do': what,
  'table': table,
  'row': row,
};

void main() {
  test('a new row gets what the database fills in, and a value that may appear once can’t appear twice', () {
    final tables = fresh();
    final account = tables.add('accounts', {'name': 'Bank A', 'type': 'bank'})!;
    expect(account['user_id'], person);
    expect(account['currency'], 'BDT');
    expect(account['tails'], isEmpty);
    expect(account['created_at'], '2026-12-12T00:00:00.000Z');
    expect(tables.add('categories', {'name': 'Food'}), isNotNull);
    expect(tables.add('categories', {'name': 'Food'}), isNull);
  });

  test('removing an entry removes what belongs to it, and empties what only points at it', () {
    final tables = fresh();
    final entry = tables.add('entries', {'kind': 'spend', 'amount_minor': 100, 'happened_at': '2026-12-08T10:00:00Z'})!;
    tables.add('corrections', {'entry_id': entry['id'], 'note': 'Lunch'});
    final time = tables.add('expected_times', {'expected_id': 'x', 'due_on': '2026-12-08', 'entry_id': entry['id']})!;
    tables.delete('entries', (e) => e['id'] == entry['id']);
    expect(tables['corrections'], isEmpty);
    expect(time['entry_id'], isNull);
  });

  test('saving works as the database does: add keeps, put changes, delete removes, corrections add up', () {
    final tables = fresh();
    final entry = tables.add('entries', {'kind': 'spend', 'amount_minor': 100, 'happened_at': '2026-12-08T10:00:00Z'})!;
    saveOnDevice(tables, [
      change('add', 'corrections', {
        'entry_id': entry['id'],
        'changed': ['party'],
        'party': 'Shop',
      }),
      change('add', 'corrections', {
        'entry_id': entry['id'],
        'changed': ['note'],
        'note': 'ignored',
      }),
      change('put', 'corrections', {
        'entry_id': entry['id'],
        'changed': ['note'],
        'note': 'Lunch',
      }),
      change('put', 'entry_categories', {'entry_id': entry['id'], 'category': 'Food'}),
    ]);
    final correction = tables.find('corrections', {'entry_id': entry['id']})!;
    expect(correction['changed'], ['party', 'note']);
    expect(correction['note'], 'Lunch');
    expect(tables['entry_categories'].single['category_id'], tables.find('categories', {'name': 'Food'})!['id']);
    saveOnDevice(tables, [
      change('delete', 'entry_categories', {'entry_id': entry['id']}),
    ]);
    expect(tables['entry_categories'], isEmpty);
  });

  test('when one change can’t be saved, none of them is', () {
    final tables = fresh();
    expect(
      () => saveOnDevice(tables, [
        change('add', 'categories', {'name': 'Food'}),
        change('add', 'no_such_table', {'name': 'x'}),
      ]),
      throwsArgumentError,
    );
    expect(tables['categories'], isEmpty);
  });

  test('rows come back filtered, ordered and paged as the app asks for them', () {
    final tables = fresh();
    for (final (name, position) in [('B', 1), ('A', 1), ('C', 0)]) {
      tables.add('categories', {'name': name, 'position': position});
    }
    final rows = answerRows(tables, 'categories', {'select': 'id,name', 'order': 'position,name', 'limit': '2'});
    expect([for (final r in rows) r['name']], ['C', 'A']);
    expect(rows.first.keys, ['id', 'name']);
    expect(
      [
        for (final r in answerRows(tables, 'categories', {'name': 'neq.A'})) r['name'],
      ],
      ['B', 'C'],
    );
  });

  test('a card’s amount goes up with spending, and a merged account counts for the one it joined', () {
    final tables = fresh();
    final card = tables.add('accounts', {'name': 'Card A', 'type': 'card'})!;
    final bank = tables.add('accounts', {'name': 'Bank A', 'type': 'bank'})!;
    final old = tables.add('accounts', {'name': 'Old', 'type': 'bank', 'status': 'merged', 'merged_into': bank['id']})!;
    tables
      ..add('balances', {'account_id': card['id'], 'amount_minor': 1000, 'confirmed_at': '2026-12-01T00:00:00Z'})
      ..add('balances', {'account_id': old['id'], 'amount_minor': 5000, 'confirmed_at': '2026-12-01T00:00:00Z'})
      ..add('entries', {
        'kind': 'card_payment',
        'from_account': old['id'],
        'to_account': card['id'],
        'amount_minor': 400,
        'happened_at': '2026-12-02T00:00:00Z',
      });
    final amounts = {for (final a in accountAmounts(tables)) a['account_id']: a['amount_minor']};
    expect(amounts, {card['id']: 600, bank['id']: 4600});
  });

  test('message text goes after 90 days, and an entry deleted 30 days ago is erased', () {
    final tables = fresh();
    final message = tables.add('messages', {
      'user_id': person,
      'channel': 'sms',
      'sender': 'SamplePay',
      'external_id': 'x',
      'received_at': '2026-09-01T00:00:00Z',
      'body': 'invented text',
    })!;
    final entry = tables.add('entries', {
      'key': 'k1',
      'kind': 'spend',
      'amount_minor': 1,
      'happened_at': '2026-09-01T00:00:00Z',
    })!;
    tables
      ..add('entry_messages', {'user_id': person, 'entry_id': entry['id'], 'message_id': message['id']})
      ..add('corrections', {'entry_id': entry['id'], 'deleted_at': '2026-11-01T00:00:00Z'})
      ..add('questions', {
        'user_id': person,
        'key': 'possible_duplicate:k1',
        'type': 'possible_duplicate',
        'detail': {},
      });
    cleanUpOnDevice(tables);
    expect(message['body'], isNull);
    expect(message['erased_at'], isNotNull);
    expect(tables['entries'], isEmpty);
    expect(tables['questions'], isEmpty);
  });
}
