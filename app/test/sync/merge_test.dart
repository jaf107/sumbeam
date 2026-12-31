import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/loading/rows.dart';
import 'package:sumbeam/local/device_gmail.dart';
import 'package:sumbeam/local/device_tables.dart';
import 'package:sumbeam/local/rebuild_on_device.dart';
import 'package:sumbeam/local/save_on_device.dart';
import 'package:sumbeam/local/views.dart';
import 'package:sumbeam/sync/merge.dart';
import 'package:sumbeam_reader/sumbeam_reader.dart';

/// Everything here is invented.
const _person = '00000000-0000-4000-8000-00000000000a';
const _sms =
    'Payment of Tk 30.00 to Sample Charity is successful. Balance Tk 303.27. TrxID AAA1BBB2CC at 10/12/2026 16:00';

var _now = DateTime.utc(2026, 12, 12, 9);

/// Our server, as far as sync sees it: every change, and which device sent it.
final _server = <(String, Row)>[];

/// One device with its own tables. It syncs the way `DeviceCalls` does.
class _Device {
  _Device(this.name);

  final String name;
  final tables = DeviceTables(person: _person, clock: () => _now);
  final state = SyncState({});

  /// Changes found right after each save, so each has the time it was made. Sent at the next sync.
  final waiting = <Row>[];

  /// Takes everything the others sent, every time, so taking a change twice is tested on the way.
  int sync() {
    final others = [
      for (final (from, change) in _server)
        if (from != name) jsonDecode(jsonEncode(change)) as Row,
    ];
    final sent = [...waiting, ...findChanges(tables, state, name)];
    waiting.clear();
    if (mergeChanges(tables, state, others)) rebuildOnDevice(tables);
    sent.addAll(findChanges(tables, state, name));
    _server.addAll([for (final change in sent) (name, change)]);
    _now = _now.add(const Duration(minutes: 1));
    return sent.length;
  }

  void save(String what, String table, Row row) {
    saveOnDevice(tables, [
      {'do': what, 'table': table, 'row': row},
    ]);
    waiting.addAll(findChanges(tables, state, name));
    _now = _now.add(const Duration(minutes: 1));
  }

  /// Reads the same SMS another device may read too.
  void readSms(String id, String text) {
    final at = DateTime.utc(2026, 12, 10, 10);
    saveMessage(
      tables,
      channel: 'sms',
      sender: 'bKash',
      externalId: id,
      receivedAt: at,
      text: text,
      result: read(text, at),
    );
    rebuildOnDevice(tables);
  }

  /// Says yes to the Inbox's question about the wallet the SMS came from.
  void addWallet() {
    save('add', 'accounts', {
      'id': '00000000-0000-4000-8000-0000000000b1',
      'name': 'bKash',
      'type': 'mfs',
      'senders': ['bKash'],
    });
    rebuildOnDevice(tables);
  }

  List<Row> get shown => [...shownEntries(tables)]..sort((a, b) => '${a['id']}'.compareTo('${b['id']}'));

  Row entry(String id) => shown.firstWhere((e) => e['id'] == id);
}

/// Both devices sync until nothing is left to send.
void _settle(_Device a, _Device b) {
  for (var round = 0; round < 5; round++) {
    if (a.sync() + b.sync() == 0) return;
  }
  fail('the devices keep sending changes');
}

/// What a person sees, without the time each row was made here.
String _view(_Device device) => jsonEncode([
  for (final table in ['accounts', 'categories', 'entry_categories', 'corrections', 'settings', 'questions'])
    [for (final row in device.tables[table]) row]..sort((x, y) => jsonEncode(x).compareTo(jsonEncode(y))),
  [for (final entry in device.shown) Map.of(entry)..remove('created_at')],
]);

const _lunch = '00000000-0000-4000-8000-0000000000e1';

Row _typed({String id = _lunch, String party = 'Lunch'}) => {
  'id': id,
  'kind': 'spend',
  'amount_minor': 30000,
  'happened_at': '2026-12-11T12:00:00Z',
  'source': 'manual',
  'party': party,
};

void main() {
  setUp(() {
    _server.clear();
    _now = DateTime.utc(2026, 12, 12, 9);
  });

  test('an entry typed on one device shows on the other, and then nothing more is sent', () {
    final (phone, laptop) = (_Device('phone'), _Device('laptop'));
    phone.save('add', 'entries', _typed());
    _settle(phone, laptop);
    expect(laptop.entry(_lunch)['party'], 'Lunch');
    expect(phone.sync() + laptop.sync(), 0);
    expect(_view(laptop), _view(phone));
  });

  test('two devices edit different things of one entry while offline, and both edits stay', () {
    final (phone, laptop) = (_Device('phone'), _Device('laptop'));
    phone.save('add', 'entries', _typed());
    _settle(phone, laptop);
    phone.save('put', 'corrections', {
      'entry_id': _lunch,
      'note': 'With Rafi',
      'changed': ['note'],
    });
    laptop.save('put', 'corrections', {
      'entry_id': _lunch,
      'amount_minor': 25000,
      'changed': ['amount_minor'],
    });
    _settle(phone, laptop);
    for (final device in [phone, laptop]) {
      expect(device.entry(_lunch)['note'], 'With Rafi');
      expect(device.entry(_lunch)['amount_minor'], 25000);
      expect(device.tables['corrections'].single['changed'], ['amount_minor', 'note']);
    }
    expect(_view(laptop), _view(phone));
  });

  test('the same thing edited on both devices keeps the later edit on both, whoever syncs first', () {
    final (phone, laptop) = (_Device('phone'), _Device('laptop'));
    phone.save('add', 'entries', _typed());
    _settle(phone, laptop);
    phone.save('put', 'entries', {'id': _lunch, 'party': 'Early name'});
    laptop.save('put', 'entries', {'id': _lunch, 'party': 'Later name'});
    laptop.sync(); // the later edit reaches the server first
    _settle(phone, laptop);
    expect(phone.entry(_lunch)['party'], 'Later name');
    expect(_view(laptop), _view(phone));
  });

  test('a device that was offline for long keeps all its edits, and takes in the others’', () {
    final (phone, laptop) = (_Device('phone'), _Device('laptop'));
    _settle(phone, laptop);
    for (var i = 1; i <= 5; i++) {
      phone.save('add', 'entries', _typed(id: '00000000-0000-4000-8000-00000000010$i', party: 'Phone $i'));
      laptop.save('add', 'entries', _typed(id: '00000000-0000-4000-8000-00000000020$i', party: 'Laptop $i'));
    }
    laptop.save('put', 'settings', {'theme': 'dusk'});
    phone.save('put', 'settings', {'ask_cash_weekly': false});
    _settle(phone, laptop);
    expect(phone.shown.length, 10);
    expect(phone.tables['settings'].single, containsPair('theme', 'dusk'));
    expect(phone.tables['settings'].single, containsPair('ask_cash_weekly', false));
    expect(_view(laptop), _view(phone));
  });

  test('a removed entry stays removed on both, even when the other device edited it meanwhile', () {
    final (phone, laptop) = (_Device('phone'), _Device('laptop'));
    phone.save('add', 'entries', _typed());
    phone.save('add', 'corrections', {'entry_id': _lunch, 'note': 'x'});
    _settle(phone, laptop);
    phone.save('delete', 'entries', {'id': _lunch});
    laptop.save('put', 'corrections', {'entry_id': _lunch, 'note': 'edited later'});
    _settle(phone, laptop);
    for (final device in [phone, laptop]) {
      expect(device.tables['entries'], isEmpty);
      expect(device.tables['corrections'], isEmpty);
    }
  });

  test('an entry removed and added again is there, on both', () {
    final (phone, laptop) = (_Device('phone'), _Device('laptop'));
    phone.save('add', 'entries', _typed());
    _settle(phone, laptop);
    phone.save('delete', 'entries', {'id': _lunch});
    _settle(phone, laptop);
    laptop.save('add', 'entries', _typed(party: 'Back'));
    _settle(phone, laptop);
    expect(phone.entry(_lunch)['party'], 'Back');
  });

  test('one SMS read on both devices is one entry, and a correction on one stays after the other rebuilds', () {
    final (phone, laptop) = (_Device('phone'), _Device('laptop'));
    phone
      ..readSms('sms-1', _sms)
      ..addWallet();
    final id = phone.shown.single['id']! as String;
    phone.save('put', 'corrections', {
      'entry_id': id,
      'note': 'Gift',
      'changed': ['note'],
    });
    _settle(phone, laptop);
    expect(laptop.shown.single['note'], 'Gift');
    // The laptop reads the same SMS by itself later, and rebuilds.
    laptop.readSms('sms-1', _sms);
    rebuildOnDevice(laptop.tables);
    _settle(phone, laptop);
    for (final device in [phone, laptop]) {
      expect(device.shown, hasLength(1));
      expect(device.shown.single['note'], 'Gift');
    }
    expect(_view(laptop), _view(phone));
  });

  for (final label in ['lent', 'work']) {
    test(
      'an entry marked as $label stays $label after a sync, a rebuild and the same SMS read on the other device',
      () {
        final (phone, laptop) = (_Device('phone'), _Device('laptop'));
        phone
          ..readSms('sms-1', _sms)
          ..addWallet();
        final id = phone.shown.single['id']! as String;
        phone.save('put', 'corrections', {
          'entry_id': id,
          'label': label,
          'changed': ['label'],
          'paid_back_minor': 1000,
        });
        _settle(phone, laptop);
        laptop.readSms('sms-1', _sms);
        // The laptop changes the note meanwhile. Both changes stay.
        laptop.save('put', 'corrections', {
          'entry_id': id,
          'note': 'For a friend',
          'changed': ['note'],
        });
        _settle(phone, laptop);
        for (final device in [phone, laptop]) {
          rebuildOnDevice(device.tables);
          final entry = device.shown.single;
          expect((entry['label'], entry['paid_back_minor'], entry['note']), (label, 1000, 'For a friend'));
        }
        expect(_view(laptop), _view(phone));
      },
    );
  }

  test('a split stays after a sync and a rebuild, and parts added on two devices offline are both kept (T13)', () {
    final (phone, laptop) = (_Device('phone'), _Device('laptop'));
    phone
      ..readSms('sms-1', _sms)
      ..addWallet();
    final id = phone.shown.single['id']! as String;
    phone
      ..save('delete', 'entry_categories', {'entry_id': id})
      ..save('add', 'entry_categories', {'entry_id': id, 'category': 'Donation', 'amount_minor': 3000, 'is_rest': true})
      ..save('add', 'entry_categories', {'entry_id': id, 'category': 'Gifts', 'amount_minor': 1000, 'is_rest': false});
    _settle(phone, laptop);
    laptop.readSms('sms-1', _sms);
    // Offline, each device adds another part.
    phone.save('add', 'entry_categories', {'entry_id': id, 'category': 'Fun', 'amount_minor': 500, 'is_rest': false});
    laptop.save('add', 'entry_categories', {'entry_id': id, 'category': 'Food', 'amount_minor': 700, 'is_rest': false});
    _settle(phone, laptop);
    for (final device in [phone, laptop]) {
      rebuildOnDevice(device.tables);
      final parts = device.tables['entry_categories'].where((r) => r['entry_id'] == id);
      final names = {for (final r in device.tables['categories']) r['id']: r['name']};
      expect(
        {for (final r in parts) '${names[r['category_id']]} ${r['is_rest']}'},
        {'Donation true', 'Gifts false', 'Fun false', 'Food false'},
      );
    }
    expect(_view(laptop), _view(phone));
  });

  test('a correction that arrives before its message waits, and counts once the message is read', () {
    final (phone, laptop) = (_Device('phone'), _Device('laptop'));
    phone
      ..readSms('sms-1', _sms)
      ..addWallet();
    final id = phone.shown.single['id']! as String;
    phone.save('put', 'corrections', {
      'entry_id': id,
      'note': 'Gift',
      'changed': ['note'],
    });
    // Only the wallet and the correction reach the laptop, as if the message were still on its way.
    phone.sync();
    _server.removeWhere((sent) => !{'corrections', 'accounts'}.contains(sent.$2['t']));
    laptop.sync();
    expect(laptop.shown, isEmpty);
    laptop.readSms('sms-1', _sms);
    expect(laptop.shown.single['note'], 'Gift');
  });

  test('an answer to an Inbox question travels, and the question isn’t asked again', () {
    final (phone, laptop) = (_Device('phone'), _Device('laptop'));
    phone.readSms('sms-1', _sms);
    laptop.readSms('sms-1', _sms);
    final question = phone.tables['questions'].first;
    expect(laptop.tables.find('questions', {'id': question['id']}), isNotNull, reason: 'the same id on both');
    phone.save('put', 'questions', {'id': question['id'], 'answer': 'no', 'answered_at': _now.toIso8601String()});
    _settle(phone, laptop);
    expect(laptop.tables.find('questions', {'id': question['id']})!['answer'], 'no');
    expect(_view(laptop), _view(phone));
  });

  test('a category made on both devices with one name is one category, and entries keep theirs', () {
    final (phone, laptop) = (_Device('phone'), _Device('laptop'));
    phone.save('add', 'entries', _typed());
    _settle(phone, laptop);
    phone.save('put', 'entry_categories', {'entry_id': _lunch, 'category': 'Gifts', 'amount_minor': 30000});
    laptop.save('add', 'categories', {'name': 'Gifts'});
    _settle(phone, laptop);
    expect(phone.tables['categories'].single['name'], 'Gifts');
    expect(laptop.tables['entry_categories'].single['category_id'], laptop.tables['categories'].single['id']);
    expect(_view(laptop), _view(phone));
  });

  test('a category renamed into one the other device made is one category, with both devices’ entries', () {
    final (phone, laptop) = (_Device('phone'), _Device('laptop'));
    phone.save('add', 'entries', _typed());
    laptop.save('add', 'entries', _typed(id: '00000000-0000-4000-8000-0000000000e2', party: 'Tea'));
    _settle(phone, laptop);
    phone.save('put', 'entry_categories', {'entry_id': _lunch, 'category': 'Food', 'amount_minor': 30000});
    laptop.save('put', 'entry_categories', {
      'entry_id': '00000000-0000-4000-8000-0000000000e2',
      'category': 'Snacks',
      'amount_minor': 30000,
    });
    laptop.tables.find('categories', {'name': 'Snacks'})!['name'] = 'Food';
    _settle(phone, laptop);
    for (final device in [phone, laptop]) {
      final food = device.tables['categories'].where((c) => c['name'] == 'Food').toList();
      expect(food, hasLength(1));
      expect(device.tables['entry_categories'].map((c) => c['category_id']), everyElement(food.single['id']));
    }
    expect(_view(laptop), _view(phone));
  });

  test('changes taken in any order give the same tables', () {
    final (phone, laptop) = (_Device('phone'), _Device('laptop'));
    phone.save('add', 'entries', _typed());
    phone.sync();
    phone.save('put', 'entries', {'id': _lunch, 'party': 'Renamed'});
    phone.save('add', 'corrections', {'entry_id': _lunch, 'note': 'n'});
    phone.sync();
    phone.save('delete', 'entries', {'id': _lunch});
    phone.save('add', 'entries', _typed(id: '00000000-0000-4000-8000-0000000000e3'));
    phone.sync();
    final changes = [for (final (_, change) in _server) change];
    final backwards = _Device('backwards');
    mergeChanges(backwards.tables, backwards.state, changes.reversed.toList());
    final forwards = _Device('forwards');
    for (final change in changes) {
      mergeChanges(forwards.tables, forwards.state, [change]);
    }
    expect(_view(backwards), _view(phone));
    expect(_view(forwards), _view(phone));
  });

  test('a new device’s own defaults don’t replace the person’s settings', () {
    final phone = _Device('phone');
    phone.save('put', 'settings', {'theme': 'dusk'});
    phone.sync();
    final laptop = _Device('laptop');
    laptop.tables.add('settings', {});
    laptop.sync();
    expect(laptop.tables['settings'].single['theme'], 'dusk');
  });
}
