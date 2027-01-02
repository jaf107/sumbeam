import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/kept/phone_copy_kind.dart';
import 'package:sumbeam/local/device_calls.dart';
import 'package:sumbeam/lock/kept_on_phone.dart';
import 'package:sumbeam/made_up/december.dart';
import 'package:sumbeam/money/money_store.dart';
import 'package:sumbeam/recovery/locked_key.dart';
import 'package:sumbeam/recovery/paper_key.dart';
import 'package:sumbeam/server/real_server.dart';

import '../small_supabase.dart';

/// A backup file made on one device and opened on another (P12). Everything here is invented.
const _paper = 'K7QM 2XWD 9PRT 4HNV 6BCF 8JSA 3EGY 5ZQK';
const _lunch = '00000000-0000-4000-8000-0000000000e1';
const _sms =
    'Payment of Tk 30.00 to Sample Charity-1-RM00000 is successful. Balance Tk 303.27. TrxID AAA1BBB2CC at 10/12/2026 16:00';

/// A copy that loses a table, as a full phone might.
class _FullCopy extends CopyWhileOpen {
  var isFull = false;

  @override
  Future<bool> write(String name, String text) async => isFull ? false : await super.write(name, text);
}

typedef _Device = ({RealServer server, DeviceCalls calls, KeptOnPhone kept});

void main() {
  late SmallSupabase supabase;

  _Device device({bool signedIn = true, PhoneCopy? copy, KeptOnPhone? keeps}) {
    final kept = keeps ?? KeptWhileOpen();
    if (signedIn) kept.write('sign-in', 'long');
    final on = copy ?? CopyWhileOpen();
    final calls = DeviceCalls(address: supabase.address, publicKey: 'public', kept: kept, copy: on);
    final server = RealServer(calls, copy: on, kept: kept, fromOutside: const {})
      ..follow(MoneyStore(december), onSignInEnded: (_) {});
    return (server: server, calls: calls, kept: kept);
  }

  Future<void> save(_Device on, String what, String table, Map<String, Object?> row) =>
      on.calls.post('/rest/v1/rpc/save_changes', {
        'changes': [
          {'do': what, 'table': table, 'row': row},
        ],
      });

  Future<void> note(_Device on, String text) => save(on, 'put', 'corrections', {
    'entry_id': _lunch,
    'note': text,
    'changed': ['note'],
  });

  Future<Object?> shown(_Device on) => on.calls.get('/rest/v1/shown_entries?select=party,note&order=party');

  /// A phone with a typed entry with a note, and a bank SMS.
  Future<_Device> oldPhone() async {
    final phone = device();
    await save(phone, 'add', 'accounts', {
      'id': '00000000-0000-4000-8000-0000000000a1',
      'name': 'bKash',
      'type': 'mobile_wallet',
      'senders': [''],
    });
    await save(phone, 'add', 'entries', {
      'id': _lunch,
      'kind': 'spend',
      'amount_minor': 30000,
      'happened_at': '2026-12-11T12:00:00Z',
      'source': 'manual',
      'party': 'Lunch',
    });
    await note(phone, 'With friends');
    await phone.calls.post('/functions/v1/sms/paste', {'text': _sms});
    expect(await shown(phone), hasLength(2));
    return phone;
  }

  /// As the file holds it.
  Future<Map<String, Object?>> backupOf(_Device on) async =>
      jsonDecode(jsonEncode(await on.server.backUp())) as Map<String, Object?>;

  setUp(() async => supabase = await SmallSupabase.start());
  tearDown(() => supabase.stop());

  test('a new phone without an account gets everything back, and keeps it with an account', () async {
    final old = await oldPhone();
    final backup = await backupOf(old);
    for (final own in ['gmail_connections', 'card_statements', 'rates', 'devices']) {
      expect((backup['rows']! as Map).containsKey(own), isFalse, reason: own);
    }

    final copy = CopyWhileOpen();
    final phone = device(signedIn: false, copy: copy);
    expect(await phone.server.keepsNothing(), isTrue);
    await phone.server.bringBack(backup);
    expect(phone.server.isGuest, isTrue);
    expect(await shown(phone), await shown(old));
    expect(await phone.server.keepsNothing(), isFalse);

    // The same SMS again makes no second entry.
    await phone.calls.post('/functions/v1/sms/paste', {'text': _sms});
    expect(await shown(phone), await shown(old));

    // It is still there after Sumbeam was closed, and after adding the account.
    final later = device(copy: copy, keeps: phone.kept);
    expect(await shown(later), await shown(old));
    Future<Object?> ids(_Device on) => on.calls.get('/rest/v1/entries?select=id&order=id');
    expect(await ids(later), await ids(old), reason: 'the same ids, so sync never shows one twice');
  });

  test('a phone with entries refuses, and keeps what it has', () async {
    final backup = await backupOf(await oldPhone());
    final phone = device();
    await save(phone, 'add', 'entries', {
      'kind': 'spend',
      'amount_minor': 5000,
      'happened_at': '2026-12-12T12:00:00Z',
      'source': 'manual',
      'party': 'Tea',
    });
    expect(await phone.server.keepsNothing(), isFalse);
    await expectLater(phone.server.bringBack(backup), throwsStateError);
    expect(await shown(phone), [
      {'party': 'Tea', 'note': null},
    ]);
  });

  test('when the phone can’t keep it, nothing is kept and nobody is signed in', () async {
    final backup = await backupOf(await oldPhone());
    final phone = device(signedIn: false, copy: _FullCopy()..isFull = true);
    await expectLater(phone.server.bringBack(backup), throwsStateError);
    expect(phone.server.isGuest, isFalse);
    expect(await phone.server.keepsNothing(), isTrue);
  });

  for (final asGuest in [false, true]) {
    test(
      'an old backup${asGuest ? ' opened without an account' : ''} never wins over a newer edit when it syncs',
      () async {
        final old = await oldPhone();
        final backup = await backupOf(old);
        await Future<void>.delayed(const Duration(milliseconds: 5));
        await note(old, 'Newer');
        final locked = await lockKey(dataKeyIn(old.kept), WayBack.paper, readPaperKey(_paper)!);
        await old.server.keepWayBack(locked);
        await old.server.syncAcrossDevices(on: true);

        final copy = CopyWhileOpen();
        var phone = device(signedIn: !asGuest, copy: copy);
        await phone.server.bringBack(backup);
        if (asGuest) phone = device(copy: copy, keeps: phone.kept);
        await phone.server.useDataKey((await openKey((await phone.server.lockedWayBack())!, readPaperKey(_paper)!))!);
        await old.calls.syncNow();
        for (final one in [old, phone]) {
          expect((await shown(one) as List).first, {'party': 'Lunch', 'note': 'Newer'});
          expect(await shown(one), hasLength(2));
        }
      },
    );
  }
}
