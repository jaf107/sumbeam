import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../kept/move_step.dart';
import '../kept/phone_copy_kind.dart';
import '../loading/rows.dart';
import '../money/make_id.dart';
import '../recovery/locked_key.dart';
import '../server/server.dart';
import '../server/server_calls.dart';
import '../sync/locked_change.dart';
import '../sync/merge.dart';
import 'backup_on_device.dart';
import 'clean_up_on_device.dart';
import 'device_gmail.dart';
import 'device_rest.dart';
import 'device_sms.dart';
import 'device_tables.dart';
import 'from_server.dart';
import 'google_keys.dart';
import 'relabel.dart';
import 'rebuild_on_device.dart';
import 'save_on_device.dart';

/// Answers the app's calls on this device, in the shape our server answers them. Sign-in and the account still go to
/// the server. Everything else stays here, locked in the [PhoneCopy], and the server never sees it.
class DeviceCalls extends ServerCalls {
  DeviceCalls({
    required super.address,
    required super.publicKey,
    required super.kept,
    required this.copy,
    super.client,
    this._clock,
    this.google,
  }) : _http = client ?? http.Client();

  static const _name = 'device';

  final PhoneCopy copy;
  final http.Client _http;
  final DateTime Function()? _clock;

  /// Where the apps get Gmail keys straight from Google. Null on the web, which asks our server.
  final GoogleKeys? google;

  Future<_Kept>? _opening;

  /// Reads what this device keeps, once. It starts empty for someone new, or for another person on this browser. A read
  /// that fails is tried again on the next call.
  Future<_Kept> _open() => _opening ??= _read().catchError((Object problem) {
    _opening = null;
    throw problem;
  });

  Future<_Kept> _read() async {
    final guest = this.guest;
    Row? user;
    try {
      if (isSignedIn) user = await super.get('/auth/v1/user') as Row;
    } on ServerProblem {
      // A guest opens without internet too, and their data never needed the sign-in.
      if (guest == null) rethrow;
    }
    // A guest's anonymous sign-in, made only for Gmail, doesn't change whose data it is.
    final account = user?['is_anonymous'] == true ? null : user?['id'] as String?;
    final person = account ?? guest ?? (throw const SignInEnded());
    final json = await _readCopy();
    if (json != null && account != null && guest != null && (json['tables'] as Row)['person'] == guest) {
      // The guest just added an account. Their data stays, with the account's id.
      // A guest who opened a backup file has known edits too.
      final sync = json['sync'] as Row?;
      final tables = relabel({...json['tables']! as Row, 'known': sync?['known']}, from: guest, to: account);
      if (tables.remove('known') case final known?) sync!['known'] = known;
      json['tables'] = tables;
    }
    final kept = json != null && (json['tables'] as Row)['person'] == person
        ? _Kept(DeviceTables.fromJson(json['tables']! as Row, clock: _clock), json)
        : _Kept(DeviceTables(person: person, clock: _clock), {});
    if (account != null && guest != null) {
      await _keep(kept);
      this.kept.remove(ServerCalls.guestName);
    }
    // As the server's daily clean-up.
    final today = kept.tables.nowText().substring(0, 10);
    if (kept.state['cleanedOn'] != today) {
      cleanUpOnDevice(kept.tables);
      kept.state['cleanedOn'] = today;
      await _keep(kept);
    }
    // The day's rates (C34), once a day. A read that fails keeps the ones already here.
    if (kept.state['ratesOn'] != today && await _readRates(kept.tables)) {
      kept.state['ratesOn'] = today;
      await _keep(kept);
    }
    // A Gmail key that couldn't be ended at Google when it was disconnected.
    if (await revokeWaiting(kept.state, _http)) await _keep(kept);
    return kept;
  }

  /// Adds the day's rates from the newest day kept here on. They are public numbers, and the request names nothing of
  /// the person's money. The server gives at most 1000 rows at once, so they come page by page.
  Future<bool> _readRates(DeviceTables tables) async {
    final newest = tables['rates'].map((r) => r['day']! as String).fold('', (a, b) => a.compareTo(b) > 0 ? a : b);
    try {
      for (var from = 0; ; from += 1000) {
        final since = newest.isEmpty ? '' : '&day=gte.$newest';
        final path = '/rest/v1/rates?select=day,currency,taka,source$since&order=day,currency&limit=1000&offset=$from';
        // They are open to everyone, so a guest reads them with no sign-in at all.
        final page = await (guest == null ? super.get(path) : getSignedOut(path));
        final rows = (page! as List).cast<Row>();
        for (final r in rows) {
          tables.add('rates', r); // a row kept already is left as it is
        }
        if (rows.length < 1000) return true;
      }
    } on Object {
      return false;
    }
  }

  Future<Row?> _readCopy() async => switch (copy) {
    final KeepsTables phone => await phone.readTables(),
    _ => switch (await copy.read(_name)) {
      final text? => jsonDecode(text) as Row,
      null => null,
    },
  };

  Future<void> _keep(_Kept kept) async {
    final whole = {...kept.state, 'tables': kept.tables.toJson()};
    await switch (copy) {
      final KeepsTables phone => phone.writeTables(whole),
      _ => copy.write(_name, jsonEncode(whole)),
    };
  }

  @override
  void forgetSignIn() {
    _opening = null;
    super.forgetSignIn();
  }

  /// A new sign-in may be a guest's new account, so the data is read again (`_read`).
  @override
  void startSignIn(Object? answer) {
    _opening = null;
    super.startSignIn(answer);
  }

  @override
  Future<Object?> get(String path) => _answer('GET', path);

  @override
  Future<Object?> post(String path, [Object? body]) => _answer('POST', path, body ?? const {});

  Future<Object?> _answer(String method, String path, [Object? sent]) async {
    // As ServerCalls sends it, so objects such as `Change` arrive as the same plain JSON the server gets.
    final body = sent == null ? null : jsonDecode(jsonEncode(sent));
    final uri = Uri.parse(path);
    final where = uri.path;
    // Sync's own tables hold only locked boxes, and live on the server.
    final isSync = where.startsWith('/rest/v1/locked_') || where.startsWith('/rest/v1/device_handoffs');
    // A guest with no sign-in is nobody to our server, and has no email or Google to list.
    if (where == '/auth/v1/user' && !isSignedIn && guest != null) return const <String, Object?>{};
    if (isSync || where.startsWith('/auth/') || where.startsWith('/functions/v1/account/')) {
      return method == 'GET' ? super.get(path) : super.post(path, body);
    }
    final kept = await _open();
    final asked = body is Row ? body : const <String, Object?>{};
    final Object? answer;
    if (where == '/rest/v1/rpc/save_changes') {
      saveOnDevice(kept.tables, (asked['changes']! as List).cast<Row>());
      answer = null;
    } else if (where.startsWith('/rest/v1/') && method == 'GET') {
      return answerRows(kept.tables, where.substring('/rest/v1/'.length), uri.queryParameters);
    } else if (where.startsWith('/functions/v1/gmail/')) {
      try {
        answer = await DeviceGmail(
          kept.tables,
          kept.state,
          this,
          _http,
          google,
        ).answer('$method ${where.substring('/functions/v1/gmail'.length)}', {...uri.queryParameters, ...asked});
      } on ServerSaidNo {
        // Kept, so "Connect Gmail again" shows on Home (`last_error`).
        await _keep(kept);
        rethrow;
      }
    } else if (where == '/functions/v1/sms/paste') {
      answer = {'message': pasteSms(kept.tables, asked['text'])};
    } else if (where == '/functions/v1/sms/key' || where == '/functions/v1/sms/stop') {
      // Never sent: a new key or "stop" would end the one the Shortcut uses on the live server now. On the device,
      // SMS come in through Gmail (P22). The server's SMS path goes after the move (docs/live-system.md, step 4).
      if (where.endsWith('/stop')) return {'ok': true};
      throw const ServerSaidNo(404, 'not_found');
    } else {
      // Nothing unknown goes to the server by mistake.
      throw const ServerSaidNo(404, 'not_found');
    }
    if (kept.sync.isOn) {
      // Found now, so each change has the time it was made, even when it is sent much later.
      kept.sync.waiting = [...kept.sync.waiting, ...findChanges(kept.tables, kept.sync, kept.sync.device(makeId))];
    }
    await _keep(kept);
    if (kept.sync.isOn) unawaited(syncNow().catchError((_) => false));
    return answer;
  }

  /// The one-time move: fills this device with the person's data from our server. Only while the device keeps none of
  /// it, so it can never write over what was made here. [onPart] hears each part as it starts. When [isCancelled]
  /// says so, nothing is kept, and it gives false.
  Future<bool> moveHere({void Function(MovePart part)? onPart, bool Function()? isCancelled}) async {
    bool cancelled() => isCancelled?.call() ?? false;
    onPart?.call(MovePart.downloading);
    final kept = await _open();
    final download = await super.get('/functions/v1/gmail/download') as Row;
    final moved = fromServer(kept.tables.person, download, clock: _clock);
    final filled = (download['tables']! as Row).keys;
    if (filled.any((table) => kept.tables[table].isNotEmpty)) throw StateError('This device keeps data already.');
    if (cancelled()) return false;

    onPart?.call(MovePart.locking);
    for (final table in filled) {
      kept.tables[table].addAll(moved[table]);
    }
    await _keep(kept);

    // The locked copy must open again and hold every row.
    onPart?.call(MovePart.checking);
    final back = (await _readCopy())?['tables'] as Row?;
    final rows = back?['rows'] as Row?;
    final isWhole = filled.every((table) => ((rows?[table] as List?) ?? const []).length == moved[table].length);
    if (isWhole && !cancelled()) return true;
    for (final table in filled) {
      kept.tables[table].clear();
    }
    await _keep(kept);
    if (!isWhole) throw StateError('The locked copy did not hold everything.');
    return false;
  }

  // The backup file

  /// Everything a backup file holds.
  Future<Row> backUp() async {
    final kept = await _open();
    return backupOf(kept.tables, kept.sync);
  }

  /// Whether a backup file can be opened here without writing over anything.
  Future<bool> keepsNothing() async => isUntouched((await _open()).tables);

  /// Fills this device with what [backUp] gave. Nothing here is written over, and when the locked copy doesn't hold
  /// everything afterwards, nothing is kept.
  Future<void> bringBack(Row backup) async {
    final kept = await _open();
    if (!isUntouched(kept.tables)) throw StateError('This device keeps data already.');
    final (:rows, :sync) = fromBackup(backup, kept.tables.person, kept.sync.device(makeId));
    final before = {
      for (final table in rows.keys) table: [...kept.tables[table]],
    };
    Future<void> fill(Map<String, List<Row>> rows) async {
      for (final MapEntry(key: table, value: list) in rows.entries) {
        kept.tables[table]
          ..clear()
          ..addAll(list);
      }
      await _keep(kept);
    }

    await fill(rows);
    final back = ((await _readCopy())?['tables'] as Row?)?['rows'] as Row?;
    if (rows.entries.any((e) => ((back?[e.key] as List?) ?? const []).length != e.value.length)) {
      await fill(before);
      throw StateError('The locked copy did not hold everything.');
    }
    kept.sync.startFromBackup(sync);
    await _keep(kept);
  }

  // Sync across devices

  /// Called when another device turned sync off everywhere.
  void Function()? onSyncStopped;

  Future<bool> isSyncing() async => (await _open()).sync.isOn;

  Future<void> syncAcrossDevices({required bool on}) async {
    final kept = await _open();
    kept.sync.isOn = on;
    await _keep(kept);
    if (on) await syncNow();
  }

  /// Turns sync off on every device and deletes the locked copy from our server (P11). First this device takes in what
  /// the others sent. When it can't, nothing is deleted and sync stays on.
  Future<void> stopSyncEverywhere() async {
    final kept = await _open();
    final key = dataKeyIn(this.kept);
    // Another device may send a change in between. Then that one is taken in too.
    for (var tries = 0; tries < 5; tries++) {
      await syncNow();
      if (!kept.sync.isOn) return; // another device just did it
      final answer = await super.post('/functions/v1/account/stop-sync', {
        'proof': await deleteProof(key),
        'device': kept.sync.device(makeId),
        'seen': kept.sync.newest,
      });
      if ((answer! as Row)['deleted'] == true) return _stopSync(kept);
    }
    throw const ServerSaidNo(503, 'still_changing');
  }

  Future<void> _stopSync(_Kept kept) async {
    kept.sync.stop();
    // Sent again when sync is turned on again.
    this.kept.remove(wayBackSentName);
    await _keep(kept);
  }

  Future<bool>? _syncing;
  var _syncAgain = false;

  /// Merges the other devices' changes, and sends this device's. True when something arrived. One sync runs at a time,
  /// and a change made meanwhile goes in one more round.
  Future<bool> syncNow() {
    if (_syncing != null) {
      _syncAgain = true;
      return _syncing!;
    }
    return _syncing = () async {
      try {
        var arrived = false;
        do {
          _syncAgain = false;
          arrived = await _syncOnce() || arrived;
        } while (_syncAgain);
        return arrived;
      } finally {
        _syncing = null;
      }
    }();
  }

  static const _page = 1000;

  Future<bool> _syncOnce() async {
    final kept = await _open();
    final sync = kept.sync;
    if (!sync.isOn) return false;
    final key = dataKeyIn(this.kept);
    final device = sync.device(makeId);
    final check = await keyCheck(key);
    // The person's locked key says which data key is theirs. Another one here: this device must be added by one that
    // syncs already. Nothing is merged, and nothing is sent.
    final theirs = switch (await super.get('/rest/v1/locked_keys?select=key_check')) {
      [{'key_check': final String found}] => found,
      _ => null,
    };
    if (theirs != null && theirs != check) throw const SyncNeedsKey();
    if (theirs == null && sync.sawKey) {
      // Another device turned sync off everywhere. Everything here stays.
      await _stopSync(kept);
      onSyncStopped?.call();
      return false;
    }
    sync.sawKey = theirs != null;
    final changes = <Row>[];
    var seen = 0;
    String? newest;
    for (var offset = 0; ; offset += _page) {
      final from = sync.readFrom == null ? '' : '&made_at=gte.${Uri.encodeQueryComponent(sync.readFrom!)}';
      final rows = (await super.get(
        '/rest/v1/locked_changes?select=box,made_at,key_check&device_id=neq.$device$from&order=made_at,id&limit=$_page&offset=$offset',
      ) as List).cast<Row>();
      for (final row in rows) {
        seen++;
        newest = row['made_at']! as String;
        // A row of another data key, or one that isn't a change, is skipped. It must not stop sync for good.
        if (row['key_check'] case final String other when other != check) continue;
        if (await openChange(row['box']! as String, key) case final change?) changes.add(change);
      }
      if (rows.length < _page) break;
    }
    // With no locked key to ask, not one opening means this device has another data key.
    // ponytail: one bad row in the last minute stops a device with no way back in until a good row comes.
    if (theirs == null && seen > 0 && changes.isEmpty) throw const SyncNeedsKey();
    // What changed here first, also while this waited, so that merging can't write over it.
    sync.waiting = [...sync.waiting, ...findChanges(kept.tables, sync, device)];
    final arrived = mergeChanges(kept.tables, sync, changes);
    if (arrived) rebuildOnDevice(kept.tables);
    // A minute back, because a change that was being saved while this read may have an earlier time.
    if (newest != null) {
      sync.newest = newest;
      sync.readFrom = DateTime.parse(newest).subtract(const Duration(minutes: 1)).toUtc().toIso8601String();
    }
    sync.waiting = [...sync.waiting, ...findChanges(kept.tables, sync, device)];
    if (sync.sendsAll) {
      sync.waiting = sync.everything;
      sync.sendsAll = false;
    }
    await _keep(kept);
    while (sync.waiting.isNotEmpty) {
      final some = sync.waiting.take(200).toList();
      await super.post('/rest/v1/locked_changes', [
        for (final change in some) {'device_id': device, 'box': await lockChange(change, key), 'key_check': check},
      ]);
      sync.waiting = sync.waiting.sublist(some.length);
      await _keep(kept);
    }
    return arrived;
  }

  /// True when this person's data comes from elsewhere, so this device must not start it anew: our server keeps it until
  /// the one-time move and step 5 (docs/live-system.md), or another device syncs it.
  Future<bool> dataWaits() async {
    if (guest != null) return false;
    final found = await Future.wait([
      super.get('/rest/v1/accounts?select=id&limit=1'),
      super.get('/rest/v1/locked_keys?select=key_check'),
    ]);
    return found.any((rows) => (rows! as List).isNotEmpty);
  }

  /// For [DeviceGmail] on the web, which asks the server only to swap the Google key. The web has no guests.
  Future<Object?> askServer(String path, Object body) => super.post(path, body);
}

class _Kept {
  _Kept(this.tables, Row state) : state = {...state}..remove('tables');

  final DeviceTables tables;

  /// Gmail's state, sync's, and when the clean-up last ran.
  final Row state;

  late final sync = SyncState(state['sync'] = state['sync'] as Row? ?? <String, Object?>{});
}

/// The other devices lock their changes with another data key. This device has to be added by one of them.
class SyncNeedsKey extends ServerProblem {
  const SyncNeedsKey() : super('Add this device from one that syncs already.');
}

/// Thrown when a request makes no sense, as the server's 400.
const badRequest = ServerSaidNo(400, 'bad_request');
