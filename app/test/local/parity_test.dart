import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/loading/rows.dart';
import 'package:sumbeam/local/device_tables.dart';
import 'package:sumbeam/local/rebuild_on_device.dart';
import 'package:sumbeam/local/views.dart';

/// `test/device_parity.test.ts` ran these steps on the server and wrote down what it saved. The device must save the
/// same. Every message, name and amount in `parity.json` is invented.
void main() {
  test('the device saves the same as the server for the same messages', () {
    final record = jsonDecode(File('test/local/parity.json').readAsStringSync()) as Row;
    final tables = DeviceTables(person: record['person']! as String, clock: () => DateTime.utc(2026, 12, 12));
    for (final a in (record['accounts']! as List).cast<Row>()) {
      tables.add('accounts', {...a, 'user_id': tables.person});
    }
    for (final step in (record['steps']! as List).cast<Row>()) {
      for (final m in (step['messages']! as List).cast<Row>()) {
        tables.add('messages', {...m, 'user_id': tables.person});
        tables.add('readings', {
          'message_id': m['id'],
          'user_id': tables.person,
          'result': m['result'],
          'reader_version': record['readerVersion'],
        });
      }
      for (final t in (step['typed']! as List).cast<Row>()) {
        tables.add('entries', {...t, 'source': 'manual'});
      }
      Object? entryOf(Object? message) {
        final link = tables['entry_messages'].firstWhere((l) => l['message_id'] == message);
        return link['entry_id'];
      }

      for (final c in (step['corrections']! as List).cast<Row>()) {
        tables.add('corrections', {'entry_id': entryOf(c['message']), 'changed': c['changed'], 'note': c['note']});
      }
      for (final d in (step['deletions']! as List).cast<Row>()) {
        tables.add('corrections', {'entry_id': entryOf(d['message']), 'deleted_at': '2026-12-11T00:00:00Z'});
      }
      for (final a in (step['answers']! as List).cast<Row>()) {
        tables.find('questions', {'key': a['key']})!
          ..['answer'] = a['answer']
          ..['answered_at'] = '2026-12-11T00:00:00Z';
      }
      rebuildOnDevice(tables);
    }
    expect(jsonDecode(jsonEncode(_saved(tables))), record['saved']);
  });
}

/// The same as `saved_` in `test/device_parity.test.ts`.
Row _saved(DeviceTables tables) {
  String? iso(Object? at) => at == null ? null : DateTime.parse(at as String).toUtc().toIso8601String();
  final entries = [...tables['entries']]..sort((a, b) => '${a['key'] ?? a['id']}'.compareTo('${b['key'] ?? b['id']}'));
  final ref = {for (final e in entries) e['id']: e['key'] ?? e['id']};
  int byText(Object a, Object b) => '$a'.compareTo('$b');
  return {
    'entries': [
      for (final e in entries)
        {
          'ref': ref[e['id']],
          'source': e['source'],
          'kind': e['kind'],
          'from': e['from_account'],
          'to': e['to_account'],
          'outside': e['outside_tail'],
          'amount': e['amount_minor'],
          'currency': e['currency'],
          'taka': e['taka_minor'],
          'rough': e['taka_is_rough'],
          'at': iso(e['happened_at']),
          'party': e['party'],
          'note': e['note'],
        },
    ],
    'links': [
      for (final l in tables['entry_messages'])
        {'ref': ref[l['entry_id']], 'message': l['message_id'], 'tails': l['tails']},
    ]..sort((a, b) => byText('${a['ref']}${a['message']}', '${b['ref']}${b['message']}')),
    'balances': [
      for (final b in [...tables['balances']]..sort((x, y) => byText(x['message_id']!, y['message_id']!)))
        {
          'account': b['account_id'],
          'amount': b['amount_minor'],
          'currency': b['currency'],
          'at': iso(b['confirmed_at']),
          'source': b['source'],
          'message': b['message_id'],
        },
    ],
    'bills': [
      for (final b in [
        ...tables['card_bills'],
      ]..sort((x, y) => byText('${x['card_id']}${x['billed_on']}', '${y['card_id']}${y['billed_on']}')))
        {
          'card': b['card_id'],
          'billed': b['billed_on'],
          'due': b['due_on'],
          'amount': b['amount_minor'],
          'minimum': b['minimum_minor'],
          'currency': b['currency'],
          'message': b['message_id'],
          'by': b['came_by'],
        },
    ],
    'questions': [
      for (final q in [...tables['questions']]..sort((x, y) => byText(x['key']!, y['key']!)))
        {'key': q['key'], 'type': q['type'], 'detail': q['detail'], 'answer': q['answer']},
    ],
    'corrections': [
      for (final c in tables['corrections'])
        {
          'ref': ref[c['entry_id']],
          'changed': [...(c['changed']! as List).cast<String>()]..sort(),
          'party': c['party'],
          'note': c['note'],
          'kind': c['kind'],
          'deleted': c['deleted_at'] != null,
        },
    ]..sort((a, b) => byText(a['ref']!, b['ref']!)),
    'amounts': [
      for (final a in accountAmounts(tables)..sort((x, y) => byText(x['account_id']!, y['account_id']!)))
        {'account': a['account_id'], 'amount': a['amount_minor'], 'source': a['source']},
    ],
  };
}
