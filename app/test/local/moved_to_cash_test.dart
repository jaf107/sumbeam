import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/local/device_tables.dart';
import 'package:sumbeam/local/save_on_device.dart';
import 'package:sumbeam/local/views.dart';

/// The same as "Moved to Cash" in `test/whole_trip_test.dart`, with what the app saves. Everything here is invented.
void main() {
  test('"Moved to Cash" raises Cash once on the phone, and Undo lowers it, while the bank stays', () {
    final tables = DeviceTables(person: '00000000-0000-4000-8000-000000000001');
    final bank = tables.add('accounts', {'name': 'Bank', 'type': 'bank', 'status': 'open'})!;
    final cash = tables.add('accounts', {'name': 'Cash', 'type': 'cash', 'status': 'open'})!;
    Map<String, Object?> balance(Object? account, int minor, String source, String at) => {
      'do': 'add',
      'table': 'balances',
      'row': {
        'id': 'b-$minor-$source',
        'account_id': account,
        'amount_minor': minor,
        'currency': 'BDT',
        'confirmed_at': at,
        'source': source,
      },
    };
    saveOnDevice(tables, [
      balance(bank['id'], 900000, 'message', '2026-12-10T00:00:00Z'),
      balance(cash['id'], 100000, 'typed', '2026-12-01T00:00:00Z'),
    ]);
    Map<Object?, Object?> amounts() => {for (final a in accountAmounts(tables)) a['account_id']: a['amount_minor']};

    // The answer's move, which the bank's amount already holds, and Cash's amount worked out with it.
    saveOnDevice(tables, [
      {
        'do': 'add',
        'table': 'entries',
        'row': {
          'id': 'e1',
          'kind': 'transfer',
          'from_account': bank['id'],
          'to_account': cash['id'],
          'amount_minor': 50000,
          'happened_at': '2026-12-10T00:00:00Z',
          'source': 'manual',
          'already_counted': true,
        },
      },
      balance(cash['id'], 150000, 'worked_out', '2026-12-12T00:00:00Z'),
    ]);
    expect(amounts(), {bank['id']: 900000, cash['id']: 150000});

    saveOnDevice(tables, [
      {
        'do': 'delete',
        'table': 'entries',
        'row': {'id': 'e1'},
      },
      balance(cash['id'], 100000, 'worked_out', '2026-12-12T00:00:01Z'),
    ]);
    expect(amounts(), {bank['id']: 900000, cash['id']: 100000});
  });
}
