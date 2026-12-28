import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/local/device_tables.dart';
import 'package:sumbeam/local/rebuild_on_device.dart';
import 'package:sumbeam_reader/sumbeam_reader.dart';

/// The same as the server's test in `test/gmail.test.ts`. Everything here is invented.
void main() {
  test('a removed account’s open questions go, answered ones stay, and Undo brings them back', () {
    final tables = DeviceTables(person: '00000000-0000-4000-8000-000000000001');
    final card = tables.add('accounts', {
      'name': 'Card A',
      'type': 'card',
      'tails': ['3333'],
      'status': 'open',
      'created_at': '2026-12-01T00:00:00Z',
    })!;
    for (final (i, at) in ['2026-12-08T10:00:00Z', '2026-12-08T10:01:00Z'].indexed) {
      final id = '00000000-0000-4000-8000-00000000000$i';
      const text = 'You spent BDT 250 at SAMPLE SHOP. Card ***3333';
      tables.add('messages', {'id': id, 'channel': 'email', 'sender': 'alerts@bank-a.example', 'received_at': at});
      tables.add('readings', {
        'message_id': id,
        'result': plain(read(text, DateTime.parse(at))),
        'reader_version': readerVersion,
      });
    }
    tables.add('questions', {'key': 'answered', 'type': 'possible_reversal', 'detail': {}, 'answer': 'yes'});
    int open() => tables['questions'].where((q) => q['type'] == 'possible_duplicate').length;

    rebuildOnDevice(tables);
    expect(open(), 1);
    card
      ..['status'] = 'removed'
      ..['status_at'] = '2026-12-09T00:00:00Z';
    rebuildOnDevice(tables);
    expect(open(), 0);
    expect(tables.find('questions', {'key': 'answered'}), isNotNull);
    card['status'] = 'open';
    rebuildOnDevice(tables);
    expect(open(), 1);
  });
}
