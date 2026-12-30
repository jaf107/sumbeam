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

  test('a removed account with a blank sender keeps its old SMS, and never hides an emailed one from a bank', () {
    final tables = DeviceTables(person: '00000000-0000-4000-8000-000000000001');
    final blank = tables.add('accounts', {
      'name': 'New account',
      'type': 'wallet',
      'senders': [''],
      'status': 'removed',
      'status_at': '2026-12-09T00:00:00Z',
      'created_at': '2026-11-01T00:00:00Z',
    })!;
    // A pasted SMS before the removal, and one the Shortcut emailed afterwards with the bank's name.
    for (final (id, sender, at, trx) in [
      ('00000000-0000-4000-8000-0000000000b1', '', '2026-12-08T10:00:00Z', 'AAA1BBB2CC'),
      ('00000000-0000-4000-8000-0000000000b2', 'SamplePay', '2026-12-10T10:00:00Z', 'DDD3EEE4FF'),
    ]) {
      final text =
          'Payment Tk 500.00 to SAMPLE SHOP is successful. Balance Tk 1,500.00. TrxID $trx at ${at.substring(8, 10)}/12/2026 16:00';
      tables.add('messages', {'id': id, 'channel': 'sms', 'sender': sender, 'received_at': at});
      tables.add('readings', {
        'message_id': id,
        'result': plain(read(text, DateTime.parse(at))),
        'reader_version': readerVersion,
      });
    }
    rebuildOnDevice(tables);
    expect([for (final e in tables['entries']) e['from_account']], [blank['id']]);
    expect([for (final q in tables['questions']) (q['detail']! as Map)['sender']], ['SamplePay']);
  });

  test('a closed card keeps its entries and questions, and a rebuild keeps it closed', () {
    final tables = DeviceTables(person: '00000000-0000-4000-8000-000000000001');
    final card = tables.add('accounts', {
      'name': 'Card A',
      'type': 'card',
      'tails': ['3333'],
      'status': 'closed',
      'status_at': '2026-12-08T12:00:00Z',
      'created_at': '2026-12-01T00:00:00Z',
    })!;
    for (final (i, at) in ['2026-12-08T10:00:00Z', '2026-12-08T10:01:00Z', '2026-12-09T10:00:00Z'].indexed) {
      final id = '00000000-0000-4000-8000-00000000000$i';
      final text = 'You spent BDT ${i == 2 ? 400 : 250} at SAMPLE SHOP. Card ***3333';
      tables.add('messages', {'id': id, 'channel': 'email', 'sender': 'alerts@bank-a.example', 'received_at': at});
      tables.add('readings', {
        'message_id': id,
        'result': plain(read(text, DateTime.parse(at))),
        'reader_version': readerVersion,
      });
    }
    List<Object?> types() => [for (final q in tables['questions']) q['type']]..sort();

    rebuildOnDevice(tables);
    expect(tables['entries'], hasLength(3));
    expect(types(), ['card_closed', 'possible_duplicate']);
    rebuildOnDevice(tables);
    expect((card['status'], card['status_at']), ('closed', '2026-12-08T12:00:00Z'));
    expect(types(), ['card_closed', 'possible_duplicate']);
  });
}
