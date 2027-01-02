import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/kept/phone_copy_kind.dart';
import 'package:sumbeam/local/device_calls.dart';
import 'package:sumbeam/lock/kept_on_phone.dart';
import 'package:sumbeam/recovery/locked_key.dart';
import 'package:sumbeam/recovery/paper_key.dart';
import 'package:sumbeam/server/real_server.dart';
import 'package:sumbeam/server/server_calls.dart';
import 'package:sumbeam/sync/hand_over.dart';
import 'package:sumbeam/sync/locked_change.dart';

import '../small_supabase.dart';

/// Everything here is invented.
const _paper = 'K7QM 2XWD 9PRT 4HNV 6BCF 8JSA 3EGY 5ZQK';

void main() {
  late SmallSupabase supabase;

  /// One device, signed in to the same account. [calls] answers on the device, as with `ON_DEVICE`.
  ({RealServer server, DeviceCalls calls}) device() {
    final kept = KeptWhileOpen()..write('sign-in', 'long');
    final copy = CopyWhileOpen();
    final calls = DeviceCalls(address: supabase.address, publicKey: 'public', kept: kept, copy: copy);
    return (server: RealServer(calls, copy: copy, kept: kept, fromOutside: const {}), calls: calls);
  }

  /// The person's first device: a way back in with a recovery key, a category, and sync on.
  Future<({RealServer server, DeviceCalls calls})> firstDevice() async {
    final phone = device();
    await phone.calls.post('/rest/v1/rpc/save_changes', {
      'changes': [
        {
          'do': 'add',
          'table': 'categories',
          'row': {'name': 'Gifts'},
        },
      ],
    });
    await phone.server.keepWayBack(await lockKey(dataKeyIn(phone.calls.kept), WayBack.paper, readPaperKey(_paper)!));
    await phone.server.syncAcrossDevices(on: true);
    return phone;
  }

  Future<List<Object?>> categories(DeviceCalls calls) async =>
      await calls.get('/rest/v1/categories?select=name') as List;

  setUp(() async => supabase = await SmallSupabase.start());
  tearDown(() => supabase.stop());

  test('a new device shows a QR code, the old one sends the key, and the new one has everything', () async {
    final phone = await firstDevice();
    final laptop = device();
    expect(await phone.server.needsAdding(), isFalse);
    expect(await laptop.server.needsAdding(), isTrue);

    final waiting = await NewDevice.start();
    final link = Uri.parse(waiting.link(Uri.parse('https://sumbeam.app/home?x=1'), 'computer'));
    expect(link.toString(), startsWith('https://sumbeam.app/#add='));
    expect(await laptop.server.tookKey(waiting), isFalse, reason: 'nothing sent yet');

    final request = readAddLink(link.fragment)!;
    expect(request.kind, 'computer');
    await phone.server.addDevice(request);
    expect(await laptop.server.tookKey(waiting), isTrue);

    expect(await categories(laptop.calls), [
      {'name': 'Gifts'},
    ]);
    expect(await laptop.server.needsAdding(), isFalse);
    expect(await laptop.server.isSyncing(), isTrue);
    expect(await supabase.sql('select 1 from public.device_handoffs'), isEmpty, reason: 'taken and deleted');
  });

  test('sync turned off everywhere deletes the locked copy, and every device keeps all it has', () async {
    final phone = await firstDevice();
    final laptop = device();
    await laptop.server.useDataKey((await openKey((await laptop.server.lockedWayBack())!, readPaperKey(_paper)!))!);
    Future<void> add(DeviceCalls calls, String name) => calls.post('/rest/v1/rpc/save_changes', {
      'changes': [
        {
          'do': 'add',
          'table': 'categories',
          'row': {'name': name},
        },
      ],
    });
    Future<Set<Object?>> names(DeviceCalls calls) async => {
      for (final row in await categories(calls)) (row! as Map)['name'],
    };
    // Sent by the laptop, and not read by the phone yet.
    await add(laptop.calls, 'Rent');
    await laptop.calls.syncNow();

    await phone.calls.stopSyncEverywhere();
    expect(await names(phone.calls), {'Gifts', 'Rent'});
    for (final table in ['locked_changes', 'locked_keys', 'device_handoffs']) {
      expect(await supabase.sql('select 1 from public.$table'), isEmpty, reason: table);
    }
    expect(await phone.server.isSyncing(), isFalse);

    // The laptop finds out the next time, sends nothing, and keeps everything.
    await laptop.calls.syncNow();
    expect(await laptop.server.isSyncing(), isFalse);
    await add(laptop.calls, 'Books');
    await laptop.calls.syncNow();
    expect(await supabase.sql('select 1 from public.locked_changes'), isEmpty);
    expect(await names(laptop.calls), {'Gifts', 'Rent', 'Books'});

    // Turned on again, both have everything, also what was made meanwhile.
    final key = dataKeyIn(phone.calls.kept);
    await phone.server.keepWayBack(await lockKey(key, WayBack.paper, readPaperKey(_paper)!));
    await phone.server.syncAcrossDevices(on: true);
    await laptop.server.syncAcrossDevices(on: true);
    await phone.calls.syncNow();
    expect(await names(phone.calls), {'Gifts', 'Rent', 'Books'});
    final tablet = device();
    await tablet.server.useDataKey(key);
    expect(await names(tablet.calls), {'Gifts', 'Rent', 'Books'});
  });

  test('an edit made before sync was off everywhere isn’t lost to an older value when it is on again', () async {
    final phone = await firstDevice();
    final laptop = device();
    await laptop.server.useDataKey((await openKey((await laptop.server.lockedWayBack())!, readPaperKey(_paper)!))!);
    Future<void> call(DeviceCalls calls, String what, Map<String, Object?> row) =>
        calls.post('/rest/v1/rpc/save_changes', {
          'changes': [
            {'do': what, 'table': what == 'add' ? 'entries' : 'corrections', 'row': row},
          ],
        });
    const lunch = '00000000-0000-4000-8000-0000000000e1';
    Map<String, Object?> note(String text) => {
      'entry_id': lunch,
      'note': text,
      'changed': ['note'],
    };
    await call(phone.calls, 'add', {
      'id': lunch,
      'kind': 'spend',
      'amount_minor': 30000,
      'happened_at': '2026-12-11T12:00:00Z',
      'source': 'manual',
      'party': 'Lunch',
    });
    await call(phone.calls, 'put', note('Old'));
    await phone.calls.syncNow();
    await laptop.calls.syncNow();
    await phone.calls.stopSyncEverywhere();
    // The laptop hasn't heard of it, and can't send this.
    await call(laptop.calls, 'put', note('New'));
    await laptop.calls.syncNow();
    await phone.server.keepWayBack(await lockKey(dataKeyIn(phone.calls.kept), WayBack.paper, readPaperKey(_paper)!));
    await phone.server.syncAcrossDevices(on: true);
    await laptop.server.syncAcrossDevices(on: true);
    await phone.calls.syncNow();
    for (final calls in [phone.calls, laptop.calls]) {
      expect(await calls.get('/rest/v1/shown_entries?select=party,note'), [
        {'party': 'Lunch', 'note': 'New'},
      ]);
    }
  });

  test('without a check on our server, nothing is deleted and sync stays on', () async {
    final phone = await firstDevice();
    await supabase.sql('alter table public.locked_keys disable trigger keep_data_key');
    await supabase.sql('update public.locked_keys set delete_check = null');
    await expectLater(phone.calls.stopSyncEverywhere(), throwsA(isA<ServerSaidNo>()));
    expect(await phone.server.isSyncing(), isTrue);
    expect(await supabase.sql('select 1 from public.locked_changes'), isNotEmpty);
  });

  test('with no other device, the recovery key opens the data on the new device', () async {
    await firstDevice();
    final laptop = device();
    final locked = (await laptop.server.lockedWayBack())!;
    expect(locked.way, WayBack.paper);
    expect(await openKey(locked, readPaperKey(_paper.replaceAll('2', 'Z'))!), isNull);
    await laptop.server.useDataKey((await openKey(locked, readPaperKey(_paper)!))!);
    expect(await categories(laptop.calls), [
      {'name': 'Gifts'},
    ]);
  });

  test('a device that isn’t added can’t replace the person’s locked key or hand out its own', () async {
    await firstDevice();
    final laptop = device();
    final own = await lockKey(dataKeyIn(laptop.calls.kept), WayBack.passcode, 'a long passcode'.codeUnits, memory: 8);
    await expectLater(laptop.server.keepWayBack(own), throwsA(isA<SyncNeedsKey>()));
    final waiting = await NewDevice.start();
    final request = readAddLink(Uri.parse(waiting.link(Uri.parse('https://sumbeam.app'), 'phone')).fragment)!;
    await expectLater(laptop.server.addDevice(request), throwsA(isA<SyncNeedsKey>()));
    expect(await supabase.sql("select locked->>'way' as way from public.locked_keys"), [
      {'way': 'paper'},
    ]);
  });

  test('a new device refuses a handed-over key that isn’t the person’s, and the server refuses a race', () async {
    await firstDevice();
    final laptop = device();
    final waiting = await NewDevice.start();
    final request = readAddLink(Uri.parse(waiting.link(Uri.parse('https://sumbeam.app'), 'computer')).fragment)!;
    // A signed-in device that isn't added hands over a key of its own.
    final me = (await laptop.calls.get('/auth/v1/user') as Map)['id'];
    await supabase.sql(
      "insert into public.device_handoffs (id, user_id, box) values ('${request.id}', '$me', "
      "'${await lockForNewDevice(newDataKey(), request)}')",
    );
    expect(await laptop.server.tookKey(waiting), isFalse);
    expect(await laptop.server.needsAdding(), isTrue);
    expect(await supabase.sql('select 1 from public.device_handoffs'), hasLength(1), reason: 'kept, not deleted');

    // It skips the app's own check and writes its locked key straight away.
    await expectLater(
      laptop.calls.put('/rest/v1/locked_keys?user_id=eq.$me', {
        'user_id': me,
        'locked': {'way': 'passcode'},
        'key_check': await keyCheck(dataKeyIn(laptop.calls.kept)),
      }),
      throwsA(isA<ServerSaidNo>()),
    );
    await expectLater(laptop.calls.delete('/rest/v1/locked_keys?user_id=eq.$me'), throwsA(isA<ServerSaidNo>()));
    expect(await supabase.sql("select locked->>'way' as way from public.locked_keys"), [
      {'way': 'paper'},
    ]);
  });

  test('a key sent to one new device opens on no other, and a link that isn’t ours is ignored', () async {
    final (one, other) = (await NewDevice.start(), await NewDevice.start());
    final request = readAddLink(Uri.parse(one.link(Uri.parse('https://sumbeam.app'), 'tablet')).fragment)!;
    final box = await lockForNewDevice(newDataKey(), request);
    expect(await one.open(box), hasLength(32));
    expect(await other.open(box), isNull);
    expect(readAddLink('add=not-an-id.abc.phone'), isNull);
    expect(readAddLink('somewhere-else'), isNull);
    final [id, key, _] = Uri.parse(one.link(Uri.parse('https://sumbeam.app'), 'tablet')).fragment
        .substring(4)
        .split('.');
    for (final wrong in ['$key==', key.substring(0, 43), '${key.substring(0, 42)}===', 'A$key']) {
      expect(readAddLink('add=$id.$wrong.tablet'), isNull, reason: wrong);
    }
  });

  test('both devices show the same code, and a link with another key, id or kind shows another', () async {
    final (one, other) = (await NewDevice.start(), await NewDevice.start());
    final link = Uri.parse(one.link(Uri.parse('https://sumbeam.app'), 'tablet')).fragment;
    final code = readAddLink(link)!.code;
    expect(code, matches(RegExp('^\\d{3}\u00A0\\d{3}\$')));
    expect(one.code('tablet'), code);
    expect(one.code('phone'), isNot(code));
    expect(other.code('tablet'), isNot(code));
    final [id, key, _] = link.substring(4).split('.');
    final otherId = '${id.substring(0, 35)}${id.endsWith('0') ? '1' : '0'}';
    expect(readAddLink('add=$otherId.$key.tablet')!.code, isNot(code));
  });
}
