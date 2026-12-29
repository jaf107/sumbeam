import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/kept/phone_copy_kind.dart';
import 'package:sumbeam/local/device_calls.dart';
import 'package:sumbeam/lock/kept_on_phone.dart';
import 'package:sumbeam/recovery/locked_key.dart';
import 'package:sumbeam/sync/locked_change.dart';

import '../small_supabase.dart';

/// Everything here is invented.
const _lunch = '00000000-0000-4000-8000-0000000000e1';

void main() {
  late SmallSupabase supabase;
  final dataKey = newDataKey();

  /// A device signed in to the same account, with the data key the person's devices share.
  DeviceCalls device({List<int>? key}) => DeviceCalls(
    address: supabase.address,
    publicKey: 'public',
    kept: KeptWhileOpen()
      ..write('sign-in', 'long')
      ..write('data-key', base64Encode(key ?? dataKey)),
    copy: CopyWhileOpen(),
  );

  Future<void> save(DeviceCalls device, String what, String table, Map<String, Object?> row) =>
      device.post('/rest/v1/rpc/save_changes', {
        'changes': [
          {'do': what, 'table': table, 'row': row},
        ],
      });

  Future<List<Object?>> lunch(DeviceCalls device) async =>
      await device.get('/rest/v1/shown_entries?select=party,note&id=eq.$_lunch') as List;

  setUp(() async => supabase = await SmallSupabase.start(8771));
  tearDown(() => supabase.stop());

  test('an entry goes from one device to the other, and the server keeps only locked boxes', () async {
    final (phone, laptop) = (device(), device());
    await save(phone, 'add', 'entries', {
      'id': _lunch,
      'kind': 'spend',
      'amount_minor': 30000,
      'happened_at': '2026-12-11T12:00:00Z',
      'source': 'manual',
      'party': 'Lunch',
    });
    await phone.syncAcrossDevices(on: true);
    await laptop.syncAcrossDevices(on: true);
    expect(await lunch(laptop), [
      {'party': 'Lunch', 'note': null},
    ]);

    // An edit on the laptop is sent by itself, and the phone takes it in.
    await save(laptop, 'put', 'corrections', {
      'entry_id': _lunch,
      'note': 'With Rafi',
      'changed': ['note'],
    });
    await laptop.syncNow();
    expect(await phone.syncNow(), isTrue);
    expect(await lunch(phone), [
      {'party': 'Lunch', 'note': 'With Rafi'},
    ]);

    final boxes = await supabase.sql('select box from public.locked_changes');
    expect(boxes, isNotEmpty);
    expect(boxes.map((row) => row['box']), everyElement(isNot(anyOf(contains('Lunch'), contains('Rafi')))));
  });

  test('a device with another data key merges nothing, and is told to be added by a device that syncs', () async {
    final phone = device();
    await save(phone, 'add', 'categories', {'name': 'Gifts'});
    await phone.syncAcrossDevices(on: true);
    final stranger = device(key: newDataKey());
    await expectLater(stranger.syncAcrossDevices(on: true), throwsA(isA<SyncNeedsKey>()));
    expect(await stranger.get('/rest/v1/categories?select=name') as List, isEmpty);
  });

  test('a row that can’t be opened is skipped, and doesn’t stop sync', () async {
    final (phone, laptop) = (device(), device());
    await save(phone, 'add', 'categories', {'name': 'Gifts'});
    await phone.syncAcrossDevices(on: true);
    // Another device of the same account adds a row of another data key and a row that isn't a box at all.
    final (mine, other) = (await keyCheck(dataKey), base64Encode(List.filled(32, 7)));
    await supabase.sql(
      "insert into public.locked_changes (user_id, device_id, box, key_check) select id, gen_random_uuid(), b, c "
      "from auth.users, (values ('not a box', '$mine'), ('AAAA', '$other')) v(b, c)",
    );
    await laptop.syncAcrossDevices(on: true);
    expect(await laptop.get('/rest/v1/categories?select=name') as List, [
      {'name': 'Gifts'},
    ]);
    await save(laptop, 'add', 'categories', {'name': 'Rent'});
    await laptop.syncNow();
    await phone.syncNow();
    expect((await phone.get('/rest/v1/categories?select=name') as List).length, 2);
  });

  test('a device that is off sends nothing', () async {
    final phone = device();
    await save(phone, 'add', 'categories', {'name': 'Gifts'});
    expect(await phone.syncNow(), isFalse);
    expect(await supabase.sql('select 1 from public.locked_changes'), isEmpty);
  });
}
