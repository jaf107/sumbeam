import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/local/device_tables.dart';
import 'package:sumbeam/local/rebuild_on_device.dart';
import 'package:sumbeam_reader/sumbeam_reader.dart';

/// The same as the server's test in `test/card_bill.test.ts`. Everything here is invented.
void main() {
  test('a bill without a due day is asked about once for the card, and the picked day survives a rebuild', () {
    final tables = DeviceTables(person: '00000000-0000-4000-8000-000000000001');
    final card = tables.add('accounts', {
      'name': 'Card A',
      'type': 'card',
      'tails': ['3333'],
      'status': 'open',
      'created_at': '2026-11-01T00:00:00Z',
    })!;
    void billArrives(String id, String at) {
      tables.add('messages', {'id': id, 'channel': 'email', 'sender': 'bills@bank-a.example', 'received_at': at});
      tables.add('readings', {
        'message_id': id,
        'result': plain(read('Credit Card ending 3333. Total Amount Due: BDT 4,000.00.', DateTime.parse(at))),
        'reader_version': readerVersion,
      });
      rebuildOnDevice(tables);
    }

    List<Object?> asked() => [
      for (final q in tables['questions'])
        if (q['type'] == 'bill_due') q['answer'],
    ];
    billArrives('00000000-0000-4000-8000-0000000000b1', '2026-11-10T04:00:00Z');
    expect(tables['questions'].single['key'], 'bill_due:${card['id']}');
    expect(asked(), [null]);

    // What the app saves when the person picks the 28th.
    tables['card_bills'].single.addAll({'due_on': '2026-11-28', 'came_by': 'person'});
    tables['questions'].single['answer'] = {'name': 'Pick the day'};
    rebuildOnDevice(tables);
    expect([for (final b in tables['card_bills']) (b['due_on'], b['came_by'])], [('2026-11-28', 'person')]);

    billArrives('00000000-0000-4000-8000-0000000000b2', '2026-12-10T04:00:00Z');
    expect(asked(), [
      {'name': 'Pick the day'},
    ]);
    expect([for (final b in tables['card_bills']) b['due_on']], ['2026-11-28', null]);
  });
}
