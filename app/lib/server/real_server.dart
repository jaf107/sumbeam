import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../kept/phone_copy_kind.dart';
import '../loading/read_why.dart';
import '../loading/rows.dart';
import '../kept/move_step.dart';
import '../local/device_calls.dart';
import '../lock/kept_on_phone.dart';
import '../money/account.dart';
import '../money/changes.dart';
import '../money/money_store.dart';
import '../money/make_id.dart';
import '../money/my_money.dart';
import '../money/source.dart';
import '../recovery/locked_key.dart';
import '../recovery/way_back_row.dart';
import '../sync/hand_over.dart';
import '../sync/locked_change.dart';
import '../saving/change.dart';
import '../saving/money_keeper.dart';
import '../settings/settings.dart';
import '../settings/signed_in_phone.dart';
import '../why/why_message.dart';
import 'email_sign_in.dart';
import 'email_start.dart';
import 'outside_page.dart';
import 'outside_sign_in.dart';
import 'server.dart';
import 'server_calls.dart';

/// What one round of reading emails did. It is [limited] when Google wants a pause before the next.
typedef _Read = ({int saved, bool more, int read, bool limited});

/// Our real server. `money_keeper.dart` does the loading and saving.
class RealServer implements Server {
  RealServer(
    this._calls, {
    required this._copy,
    this._pause = const Duration(seconds: 4),
    required KeptOnPhone kept,
    Map<String, String>? fromOutside,
    this._openPage = openOutsidePage,
    Future<Map<String, String>> Function(Uri address)? openSignIn = openSignInPage,
  }) : _fromOutside = fromOutside ?? takeOutsideAnswer() {
    _outside = OutsideSignIn(_calls, kept, _fromOutside, openSignIn);
    // Then it says nothing about Gmail.
    if (_outside.isBack) _fromOutside = const {};
  }

  final ServerCalls _calls;
  late final _email = EmailSignIn(_calls);

  /// How long to wait before asking the server again whether something arrived.
  final Duration _pause;

  /// What Google or Apple answered, when the person is just back from its page.
  Map<String, String> _fromOutside;

  /// Opens Google's page for Gmail, and gives back what Google answered. The web app leaves for Google's page and starts
  /// again when it comes back, so there this never ends.
  final Future<Map<String, String>> Function(Uri address) _openPage;
  late final OutsideSignIn _outside;

  /// Google lets an app read about 100 emails a minute. After that, the server says so and this waits before going on.
  Duration get _gmailPause => _pause * 4;

  /// How often in a row it waits without a single email read.
  static const _mostPauses = 10;

  final PhoneCopy _copy;
  late final _keeper = MoneyKeeper(_calls, _copy, readNewEmails: _readNewEmails, pause: _pause * 3);

  @override
  bool get isSignedIn => _calls.isSignedIn;

  @override
  bool get isGuest => _calls.guest != null;

  @override
  bool get mayStartAsGuest => _calls is DeviceCalls && !kIsWeb;

  @override
  Future<void> startAsGuest() async => _calls.kept.write(ServerCalls.guestName, makeId());

  @override
  void follow(MoneyStore store, {required void Function(String because) onSignInEnded}) {
    if (_calls case final DeviceCalls device) {
      device.onSyncStopped = () {
        _syncStopped = true;
        store.say(syncStoppedElsewhere);
      };
    }
    _store = store;
    _keeper.follow(store, onSignInEnded: onSignInEnded);
  }

  late MoneyStore _store;
  var _syncStopped = false;

  static const syncStoppedElsewhere = 'Sync was turned off on another device. Everything here stays.';

  // Signing in

  @override
  Future<Set<SignIn>> waysIn() => _outside.waysIn();

  @override
  Future<void> sendCode(String email, {bool forThisAccount = false}) =>
      _email.sendCode(email, forThisAccount: forThisAccount);

  @override
  Future<SignedIn> checkCode(String email, String code, {bool forThisAccount = false}) =>
      _email.checkCode(email, code, forThisAccount: forThisAccount);

  @override
  Future<SignedIn?> signInWith(SignIn way) async {
    await _outside.start(way);
    // On the iPhone the answer is here already. The web app gets it after loading again.
    return finishSignIn();
  }

  @override
  bool get isBackFromSignIn => _outside.isBackFromSignIn;

  @override
  Future<SignedIn?> finishSignIn() => _outside.finishSignIn();

  @override
  Future<bool> connect(SignIn way) async {
    await _keeper.saveAll();
    await _outside.start(way, forThisAccount: true);
    // On the iPhone the answer is here already. The web app gets it after loading again.
    final connected = await finishConnecting();
    if (connected?.problem case final problem?) throw ServerProblem(problem);
    return connected != null;
  }

  @override
  Future<({SignIn way, String? problem})?> finishConnecting() => _outside.finishConnecting();

  @override
  Future<void> disconnect(SignIn way) => _outside.disconnect(way);

  @override
  Future<WhyMessage> why(String message) async =>
      readWhy(await _calls.get('/functions/v1/gmail/message?id=$message') as Row);

  @override
  Future<bool> openBills(String card, String password) async =>
      (await _calls.post('/functions/v1/gmail/bill-password', {'card': card, 'password': password}) as Row)['opened'] ==
      true;

  @override
  Future<void> forgetBillPassword(String card) => _calls.post('/functions/v1/gmail/forget-password', {'card': card});

  @override
  Future<({Uint8List pdf, String? password})?> statementPdf(String statement) async {
    final got = await _calls.get('/functions/v1/gmail/statement?id=${Uri.encodeQueryComponent(statement)}') as Row;
    final pdf = got['pdf'] as String?;
    return pdf == null ? null : (pdf: base64Decode(pdf), password: got['password'] as String?);
  }

  @override
  Future<List<SignedInPhone>> phones() async => [
    for (final row in (await _calls.get('/functions/v1/account/phones') as List).cast<Row>())
      SignedInPhone(
        id: row['id']! as String,
        name: row['name']! as String,
        lastUsed: dhakaDay(DateTime.parse(row['lastUsed']! as String)),
        isThis: row['isThis']! as bool,
      ),
  ];

  @override
  Future<void> signOutPhone(String id) => _calls.post('/functions/v1/account/sign-out', {'id': id});

  @override
  Future<void> signOut({bool evenIfUnsaved = false}) async {
    if (!evenIfUnsaved) await _keeper.saveAll();
    // First this phone, so nothing stays on it even without internet.
    await _keeper.forget();
    _calls.kept.remove(ServerCalls.guestName);
    await _email.signOut();
  }

  /// Kept once this device's data key is the person's: it made the first one, or another device or the way back in
  /// gave it.
  static const _keyIsTheirs = 'data-key-in';

  Future<LockedKey?> _lockedOnServer() async => switch (await _calls.get('/rest/v1/locked_keys?select=locked')) {
    [{'locked': final Row locked}] => LockedKey.fromJson(locked),
    _ => null,
  };

  @override
  Future<void> keepWayBack(LockedKey locked) async {
    // A device that isn't added yet has a key of its own. It must never replace the person's.
    if (await needsAdding()) throw const SyncNeedsKey();
    final me = (await _calls.get('/auth/v1/user') as Row)['id'];
    // The server refuses it too when the key there is another data key, also when two devices race here.
    await _calls.put('/rest/v1/locked_keys?user_id=eq.$me', {
      'user_id': me,
      'locked': locked.toJson(),
      'key_check': await keyCheck(dataKeyIn(_calls.kept)),
      'delete_check': await deleteCheck(dataKeyIn(_calls.kept)),
    });
    _calls.kept.write(_keyIsTheirs, 'yes');
  }

  @override
  Future<bool> needsAdding() async =>
      !isGuest && _calls.kept.read(_keyIsTheirs) == null && await _lockedOnServer() != null;

  @override
  Future<LockedKey?> lockedWayBack() => _lockedOnServer();

  @override
  Future<bool> tookKey(NewDevice device) async {
    final found = await _calls.get('/rest/v1/device_handoffs?select=box&id=eq.${device.id}') as List;
    if (found.isEmpty) return false;
    final key = await device.open((found.single as Row)['box']! as String);
    // A key that isn't the person's is never used. The row stays, so nobody can swap in another by deleting it.
    if (key == null || !await _isTheirs(key)) return false;
    await _calls.delete('/rest/v1/device_handoffs?id=eq.${device.id}');
    await useDataKey(key);
    return true;
  }

  /// True when [key] is the person's data key: their locked key on the server says so, or else it opens their locked
  /// changes. With neither there, any key is theirs, because there is nothing yet to lock it out of.
  Future<bool> _isTheirs(List<int> key) async {
    final check = await keyCheck(key);
    final row = switch (await _calls.get('/rest/v1/locked_keys?select=key_check')) {
      [final Row row] => row,
      _ => null,
    };
    if (row?['key_check'] case final String theirs) return theirs == check;
    // The oldest, which the person's first device made before anyone else could add rows.
    final changes = await _calls.get('/rest/v1/locked_changes?select=box,key_check&order=made_at&limit=20') as List;
    if (changes.isEmpty) return true;
    for (final change in changes.cast<Row>()) {
      if (change['key_check'] == check || await openChange(change['box']! as String, key) != null) return true;
    }
    return false;
  }

  @override
  Future<void> addDevice(AddRequest request) async {
    if (await needsAdding()) throw const SyncNeedsKey();
    final box = await lockForNewDevice(dataKeyIn(_calls.kept), request);
    await _calls.post('/rest/v1/device_handoffs', {'id': request.id, 'box': box});
  }

  @override
  Future<void> useDataKey(List<int> dataKey) async {
    final kept = _calls.kept..write(dataKeyName, base64Encode(dataKey));
    // The web locks the key before it stores it. The mark must never be stored without the key it marks.
    await kept.saved();
    kept.write(_keyIsTheirs, 'yes');
    if (await _lockedOnServer() case final locked?) keepWayBackHere(kept, locked);
    await syncAcrossDevices(on: true);
  }

  @override
  Future<bool> isSyncing() async => switch (_calls) {
    final DeviceCalls device => await device.isSyncing(),
    _ => false,
  };

  @override
  Future<bool> canMoveHere() async {
    if (_calls is! DeviceCalls) return false;
    for (final table in ['accounts', 'messages', 'entries']) {
      if ((await _calls.get('/rest/v1/$table?select=id&limit=1') as List).isNotEmpty) return false;
    }
    return true;
  }

  @override
  Future<({int entries, int accounts})?> moveHere({
    void Function(MovePart part)? onPart,
    bool Function()? isCancelled,
  }) async {
    final device = _calls as DeviceCalls;
    if (!await device.moveHere(onPart: onPart, isCancelled: isCancelled)) return null;
    Future<int> count(String table) async => (await device.get('/rest/v1/$table?select=id') as List).length;
    return (entries: await count('entries'), accounts: await count('accounts'));
  }

  @override
  Future<void> syncAcrossDevices({required bool on}) => (_calls as DeviceCalls).syncAcrossDevices(on: on);

  @override
  Future<void> stopSyncEverywhere() async {
    await _keeper.saveAll();
    await (_calls as DeviceCalls).stopSyncEverywhere();
  }

  @override
  Future<Map<String, Object?>> backUp() async {
    await _keeper.saveAll();
    return (_calls as DeviceCalls).backUp();
  }

  /// A new phone has nobody yet, and so nothing.
  @override
  Future<bool> keepsNothing() async => (!isSignedIn && !isGuest) || await (_calls as DeviceCalls).keepsNothing();

  @override
  Future<void> bringBack(Map<String, Object?> backup) async {
    final wasNobody = !isSignedIn && !isGuest;
    if (wasNobody) await startAsGuest();
    try {
      await (_calls as DeviceCalls).bringBack(backup);
    } catch (_) {
      // Then the first page is still the right one the next time Sumbeam opens.
      if (wasNobody) await signOut(evenIfUnsaved: true);
      rethrow;
    }
  }

  @override
  Future<String> sendDeleteCode() async {
    if (await _calls.get('/auth/v1/user') case {'email': final String email} when email.isNotEmpty) {
      await _email.sendCode(email);
      return email;
    }
    throw const ServerProblem('That didn’t work. Try again in a moment.');
  }

  @override
  Future<void> deleteAccount(String email, String code) async {
    // Checking the code starts a new sign-in, and `server/account.ts` deletes only for one that began with a code.
    await _email.checkCode(email, code);
    try {
      await _calls.post('/functions/v1/account/delete');
    } on ServerProblem catch (problem) {
      // The code is used up now, so typing it again would only say it's wrong.
      await _email.sendCode(email).catchError((_) {});
      throw ServerProblem(switch (problem) {
        ServerSaidNo(why: 'fresh_code') => 'That code is too old. A new one is on its way.',
        _ => '${problem.message} A new code is on its way.',
      });
    }
    await _keeper.forget();
    _calls.forgetSignIn();
  }

  // Loading

  @override
  Future<MyMoney> open() async => await _keeper.readCopy() ?? await loadMoney();

  @override
  Future<MyMoney> loadMoney() async {
    final (_, money) = await _keeper.load();
    if (money.accounts.isNotEmpty || await _dataWaits()) return money;
    final next = money.withAccount(const Account(name: 'Cash', kind: AccountKind.cash, amount: null));
    await _keeper.saveNow(money, next);
    return (await _keeper.load()).$2;
  }

  /// A device that keeps nothing yet gets the person's accounts from the move or from sync. A Cash made here would stop
  /// the move (`canMoveHere`), or come to every device a second time.
  Future<bool> _dataWaits() async => switch (_calls) {
    final DeviceCalls device => await device.dataWaits(),
    _ => false,
  };

  @override
  Future<bool> catchUp({bool isFirst = false}) async {
    // What the other devices changed shows with the rest. Without internet, the keeper finds that out by itself.
    if (_calls case final DeviceCalls device) {
      await device.syncNow().catchError((_) => false, test: (e) => e is ServerProblem);
    }
    final isDone = await _keeper.catchUp(isFirst: isFirst);
    // Showing what is new takes the words away, so they are said again.
    if (_syncStopped) _store.say(syncStoppedElsewhere);
    _syncStopped = false;
    return isDone;
  }

  // Gmail

  @override
  Future<GmailAnswer> connectGmail({StartChoice? start}) async {
    await _keeper.saveAll();
    // The iPhone and Mac apps get Google's answer back in Apple's sign-in window (`server/routes.ts`).
    final back = signInReturn == null ? null : 'app';
    final address = switch (await _calls.post('/functions/v1/gmail/start', {'choice': ?start?.name, 'back': ?back})) {
      {'url': final String url} => Uri.tryParse(url),
      _ => null,
    };
    // Someone who types their Google password has to be on Google's page.
    if (address == null || address.origin != 'https://accounts.google.com') throw ServerProblem.noInternet;
    _outside.forget();
    _fromOutside = await _openPage(address);
    // Closing the window is the same as saying no on Google's page.
    return await finishGmail() ?? GmailAnswer.refused;
  }

  @override
  Future<GmailAnswer?> finishGmail() async {
    final answer = _fromOutside;
    if (answer.isEmpty) return null;
    var result = GmailAnswer.refused;
    if (answer case {'code': final code, 'state': final state}) {
      try {
        await _calls.post('/functions/v1/gmail/finish', {'code': code, 'state': state});
        result = GmailAnswer.allowed;
      } on ServerSaidNo {
        // The box for reading emails wasn't ticked, or it took too long. Trying again solves both.
      }
    }
    _fromOutside = const {};
    return result;
  }

  static const _startDay = '/functions/v1/gmail/start-day';

  @override
  Future<EmailStart?> emailStart() async => _startFrom(await _calls.get(_startDay));

  @override
  Future<int> olderEmails(StartChoice choice, DateTime day) async =>
      switch (await _calls.get('/functions/v1/gmail/older?choice=${choice.name}&day=${dateText(day)}')) {
        {'count': final int count} => count,
        _ => throw ServerProblem.noInternet,
      };

  @override
  Future<EmailStart> readEmailsFrom(StartChoice choice, DateTime day) async =>
      _startFrom(await _calls.post(_startDay, {'choice': choice.name, 'day': dateText(day)})) ??
      (throw ServerProblem.noInternet);

  @override
  Future<EmailStart> readAgain(DateTime day) async {
    try {
      return _startFrom(await _calls.post('/functions/v1/gmail/read-again', {'day': dateText(day)})) ??
          (throw ServerProblem.noInternet);
    } on ServerSaidNo catch (no) {
      if (no.why != 'busy') rethrow;
      throw const ServerProblem('Sumbeam is reading your emails right now. Try again in a minute.');
    }
  }

  EmailStart? _startFrom(Object? answer) {
    if (answer case {
      'start': final Row start && {'choice': final String choice, 'day': final String day, 'older': final Row? older},
    }) {
      int count(String name) => older?[name] as int? ?? 0;
      return EmailStart(
        StartChoice.values.byName(choice),
        DateTime.parse('${day}T00:00:00Z'),
        checkedAt: switch (start['checked']) {
          final String checked => DateTime.parse(checked),
          _ => null,
        },
        isUnfinished: start['reading'] == true,
        total: count('total'),
        left: count('left'),
        added: count('added'),
        waiting: count('waiting'),
      );
    }
    return null;
  }

  /// Lets the server read until nothing is left. [onSome] is called after each round that found something.
  Future<EmailsRead> _readNewEmails({Future<void> Function()? onSome}) async {
    // Turned off, or it needs the person's permission again. Home says so.
    if (!_keeper.shown.sourceOf(SourceKind.gmail).isWorking) return (hasNew: false, isDone: true);
    var hasNew = false;
    var pauses = 0;
    while (true) {
      final _Read? result;
      try {
        result = await _sync();
      } on ServerSaidNo catch (no) {
        // Google wants the person's permission again. Loading once more shows that.
        if (no.why != 'reconnect') rethrow;
        return (hasNew: true, isDone: true);
      }
      if (result == null) {
        // The server is reading by itself right now. What it finds is new here too.
        hasNew = true;
        if (++pauses > _mostPauses) return (hasNew: hasNew, isDone: false);
        await Future<void>.delayed(_pause);
        await onSome?.call();
        continue;
      }
      hasNew = hasNew || result.saved > 0;
      if (!result.more) return (hasNew: hasNew, isDone: true);
      if (result.saved > 0) await onSome?.call();
      if (!result.limited) continue;
      if (result.read > 0) pauses = 0;
      if (++pauses > _mostPauses) return (hasNew: hasNew, isDone: false);
      await Future<void>.delayed(_gmailPause);
    }
  }

  /// Reads the next emails. Null when the server is reading them already.
  Future<_Read?> _sync() async => switch (await _calls.post('/functions/v1/gmail/sync')) {
    {
      'result': {
        'saved': final int saved,
        'more': final bool more,
        'read': final int read,
        'limited': final bool limited,
      },
    } =>
      (saved: saved, more: more, read: read, limited: limited),
    {'result': 'busy'} => null,
    _ => throw const ServerProblem('Gmail isn’t connected any more. Connect it again.'),
  };

  // SMS

  static const _newestSms = '/rest/v1/messages?select=id&channel=eq.sms&order=received_at.desc,id&limit=1';

  Future<String?> _findNewestSms() async => switch (await _calls.get(_newestSms)) {
    [{'id': final String id}] => id,
    _ => null,
  };

  @override
  Future<String> newSmsKey() async => switch (await _calls.post('/functions/v1/sms/key')) {
    {'key': final String key} => key,
    _ => throw ServerProblem.noInternet,
  };

  /// `server/sms.ts` saves an SMS the moment it comes, so its time is when it was saved. An SMS that comes as an email
  /// is read later, at least seconds after the time the email gives.
  // ponytail: a pasted SMS looks the same, so someone who only pasted is told about the old Shortcut too. The app may
  // not read external_id, which tells them apart; a server answer would.
  @override
  Future<bool> hadOldShortcut() async =>
      switch (await _calls.get('/rest/v1/messages?select=received_at,created_at&channel=eq.sms')) {
        final List<Object?> rows => rows.any(
          (row) => switch (row) {
            {'received_at': final String came, 'created_at': final String saved} =>
              DateTime.parse(saved).difference(DateTime.parse(came)).inSeconds.abs() < 2,
            _ => false,
          },
        ),
        _ => false,
      };

  @override
  Future<Account?> firstSms() async {
    // Only an SMS newer than the newest one now counts.
    String? last;
    try {
      last = await _findNewestSms();
    } on ServerProblem {
      // Then any SMS counts, which is still one that came.
    }
    for (var i = 0; i < 150; i++) {
      try {
        // The SMS comes as an email, so Gmail is read every 20 seconds instead of every 5 minutes.
        if (i % 5 == 0) await _readNewEmails();
        final newest = await _findNewestSms();
        if (newest != null && newest != last) {
          last = newest;
          final account = await _accountOf(newest);
          if (account != null) return account;
        }
      } on SignInEnded {
        rethrow;
      } on ServerProblem {
        // The person may be in another app, where a request can get lost.
      }
      await Future<void>.delayed(_pause);
    }
    return null;
  }

  @override
  Future<Account?> readPasted(String sms) async =>
      switch (await _calls.post('/functions/v1/sms/paste', {'text': sms})) {
        {'message': final String message} => _accountOf(message),
        _ => null,
      };

  /// The account an SMS is about. One that Sumbeam didn't know yet is added, because the person just asked for it.
  Future<Account?> _accountOf(String message) async {
    var (tables, money) = await _keeper.load();
    final asked = tables['questions'].where((row) => (row['detail']! as Row)['newest'] == message).firstOrNull;
    if (money.questions.where((q) => q.id == asked?['id']).firstOrNull case final question?) {
      await _keeper.saveNow(money, money.withAnswer(question.id, question.answers.first));
      (_, money) = await _keeper.load();
    }
    _keeper.show(money);
    final found = await _calls.get('/rest/v1/entry_messages?select=entry_id&message_id=eq.$message&limit=1');
    if (found case [{'entry_id': final String id}]) return money.accountCalled(_keeper.accountOfEntry(id) ?? '');
    return null;
  }
}
