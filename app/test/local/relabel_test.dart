import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/local/device_tables.dart';
import 'package:sumbeam/local/relabel.dart';

/// A guest adds an account: their data gets the account's id, with the same ids another device of the account makes.
void main() {
  const guest = 'guest-label', account = 'account-id';

  DeviceTables tablesOf(String person) {
    final tables = DeviceTables(person: person, clock: () => DateTime.utc(2026, 12, 31));
    final message = tables.add('messages', {'channel': 'email', 'sender': 'bank', 'external_id': 'gmail-1'})!;
    // As the reader makes them: the key names the message.
    final entry = tables.add('entries', {'kind': 'spend', 'amount_minor': 32000, 'key': message['id']})!;
    tables.add('questions', {'key': 'unclear:${message['id']}', 'type': 'unclear'});
    tables.add('entry_messages', {'entry_id': entry['id'], 'message_id': message['id']});
    tables.add('accounts', {'id': 'typed-account', 'name': 'Cash', 'type': 'cash'});
    return tables;
  }

  test('ids made from the label are made again from the account, everywhere they are named', () {
    final moved = DeviceTables.fromJson(relabel(tablesOf(guest).toJson(), from: guest, to: account));
    final elsewhere = tablesOf(account);
    expect(moved.person, account);
    for (final table in ['messages', 'entries', 'entry_messages', 'questions']) {
      expect(moved[table], elsewhere[table], reason: table);
    }
    // An id that isn't made from the label stays.
    expect(moved['accounts'].single['id'], 'typed-account');
    expect(moved['accounts'].single['user_id'], account);
  });
}
