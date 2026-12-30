import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/loading/rows.dart';
import 'package:sumbeam/local/device_tables.dart';
import 'package:sumbeam/local/rebuild_on_device.dart';
import 'package:sumbeam/local/views.dart';
import 'package:sumbeam_reader/sumbeam_reader.dart';

/// The day's rate on the device (C34). Everything here is invented.
void main() {
  test('a foreign purchase uses the day\'s rate, and the person\'s own taka always wins', () {
    final tables = DeviceTables(person: '00000000-0000-4000-8000-000000000001');
    tables.add('accounts', {
      'name': 'Card A',
      'type': 'card',
      'tails': ['3333'],
      'status': 'open',
      'created_at': '2026-12-01T00:00:00Z',
    });
    const id = '00000000-0000-4000-8000-0000000000c1', at = '2026-12-08T10:00:00Z';
    tables.add('messages', {'id': id, 'channel': 'email', 'sender': 'alerts@bank-a.example', 'received_at': at});
    tables.add('readings', {
      'message_id': id,
      'result': plain(read('You spent USD 20.00 at SAMPLE SHOP. Card ***3333', DateTime.parse(at))),
      'reader_version': readerVersion,
    });
    Row shown() => shownEntries(tables).single;

    rebuildOnDevice(tables);
    expect((shown()['taka_minor'], shown()['taka_is_rough']), (250000, true)); // the fixed table

    tables.add('rates', {'day': '2026-12-08', 'currency': 'USD', 'taka': 122, 'source': 'currency-api'});
    rebuildOnDevice(tables);
    expect((shown()['taka_minor'], shown()['taka_is_rough']), (244000, true));

    final entry = tables['entries'].single;
    tables.add('corrections', {
      'entry_id': entry['id'],
      'changed': ['taka_minor'],
      'taka_minor': 260000,
    });
    tables.add('rates', {'day': '2026-12-07', 'currency': 'USD', 'taka': 121, 'source': 'currency-api'});
    rebuildOnDevice(tables);
    expect((shown()['taka_minor'], shown()['taka_is_rough']), (260000, false));
    expect(tables['corrections'].single['taka_minor'], 260000);
  });
}
