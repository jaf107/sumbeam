import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/loading/rows.dart';
import 'package:sumbeam/local/device_tables.dart';
import 'package:sumbeam/local/from_server.dart';
import 'package:sumbeam/local/rebuild_on_device.dart';

/// The invented messages of `parity.json`, as our server would send them: every entry and question with a random id.
({String person, Row download}) _fromServer() {
  final record = jsonDecode(File('test/local/parity.json').readAsStringSync()) as Row;
  final person = record['person']! as String;
  final tables = DeviceTables(person: person, clock: () => DateTime.utc(2026, 12, 12));
  for (final a in (record['accounts']! as List).cast<Row>()) {
    tables.add('accounts', {...a, 'user_id': person});
  }
  final step = ((record['steps']! as List).first as Row)['messages']! as List;
  for (final m in step.cast<Row>()) {
    tables.add('messages', {...m, 'user_id': person});
    tables.add('readings', {'message_id': m['id'], 'user_id': person, 'result': m['result'], 'reader_version': 99});
  }
  rebuildOnDevice(tables);
  final rows = jsonDecode(jsonEncode(tables.toJson()['rows'])) as Row;
  var n = 0;
  String random() => '90000000-0000-4000-8000-${'${++n}'.padLeft(12, '0')}';
  for (final e in (rows['entries']! as List).cast<Row>()) {
    final id = random();
    for (final l in (rows['entry_messages']! as List).cast<Row>().where((l) => l['entry_id'] == e['id'])) {
      l['entry_id'] = id;
    }
    e['id'] = id;
  }
  for (final q in (rows['questions']! as List).cast<Row>()) {
    q['id'] = random();
  }
  return (person: person, download: {'tables': rows, 'unreadable': 0});
}

Row _rows(Row download, String table) => ((download['tables']! as Row)[table]! as List).cast<Row>().first;

void main() {
  test('entries get the ids every device makes, and what the person did follows them', () {
    final (:person, :download) = _fromServer();
    final entry = _rows(download, 'entries');
    final tables = download['tables']! as Row;
    tables['corrections'] = [
      {
        'entry_id': entry['id'],
        'user_id': person,
        'changed': ['note'],
        'note': 'Rent',
      },
    ];
    tables['card_fee_years'] = [
      {'id': 'f0000000-0000-4000-8000-000000000001', 'user_id': person, 'card_id': null, 'kept_charge': entry['id']},
    ];
    final question = _rows(download, 'questions')['key'];

    final device = fromServer(person, download);

    final moved = device.find('entries', {'key': entry['key']})!;
    expect(moved['id'], device.idFromKey('entries', moved));
    expect(device.find('corrections', {'entry_id': moved['id']})!['note'], 'Rent');
    expect(device['card_fee_years'].single['kept_charge'], moved['id']);
    final asked = device.find('questions', {'key': question})!;
    expect(asked['id'], device.idFromKey('questions', asked));
    expect(device['entries'].length, (tables['entries']! as List).length);
  });

  test('nothing is kept when a text could not be opened', () {
    final (:person, :download) = _fromServer();
    expect(() => fromServer(person, {...download, 'unreadable': 1}), throwsStateError);
  });

  test("nothing is kept when a row belongs to someone else", () {
    final (:person, :download) = _fromServer();
    _rows(download, 'accounts')['user_id'] = '00000000-0000-4000-8000-00000000000b';
    expect(() => fromServer(person, download), throwsStateError);
  });

  test('nothing is kept when the rebuild would lose what the person changed', () {
    final (:person, :download) = _fromServer();
    final tables = download['tables']! as Row;
    // An entry no message here makes, with a note on it: the rebuild would remove both.
    (tables['entries']! as List).add({
      'id': '90000000-0000-4000-8000-000000000999',
      'user_id': person,
      'kind': 'spend',
      'source': 'message',
      'key': 'gone',
      'amount_minor': 100,
    });
    tables['corrections'] = [
      {
        'entry_id': '90000000-0000-4000-8000-000000000999',
        'user_id': person,
        'changed': ['note'],
        'note': 'Kept',
      },
    ];
    expect(() => fromServer(person, download), throwsStateError);
  });
}
