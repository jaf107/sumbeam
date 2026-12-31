import 'dart:async';
import 'dart:convert';

import '../kept/phone_copy_kind.dart';
import '../loading/load_tables.dart';
import '../local/device_calls.dart';
import '../loading/read_money.dart';
import '../loading/rows.dart';
import '../money/changes.dart';
import '../money/entry.dart';
import '../money/money_store.dart';
import '../money/my_money.dart';
import '../money/setup_left.dart';
import '../money/source.dart';
import '../server/server.dart';
import '../server/server_calls.dart';
import 'change.dart';
import 'changes_between.dart';
import 'entry_text.dart';
import 'save_queue.dart';
import 'saved.dart';

/// Whether there was anything new, and whether everything up to now is read.
typedef EmailsRead = ({bool hasNew, bool isDone});

/// Loads the person's money into the store, and saves what they change there.
///
/// Without internet, Sumbeam shows what this phone kept. New entries stay on the phone until there is internet again.
/// Every other change goes back, because a change from another phone or a new message could contradict it.
class MoneyKeeper {
  MoneyKeeper(this._calls, this._copy, {required this._readNewEmails, this._pause = const Duration(seconds: 10)})
    : _nextPause = _pause;

  static const _longestPause = Duration(minutes: 2);

  final ServerCalls _calls;
  final PhoneCopy _copy;

  /// A build that keeps everything here has its own names. On the move day it replaces the server's build in the same
  /// browser or phone, and must never show or send again what that build kept (docs/live-system.md, step 4).
  late final _names = _calls is DeviceCalls ? 'device-' : '';

  /// Lets the server look into Gmail. It calls [onSome] whenever it found something and there is more to read.
  final Future<EmailsRead> Function({Future<void> Function()? onSome}) _readNewEmails;

  /// How long to wait before trying again without internet.
  final Duration _pause;
  Duration _nextPause;
  Timer? _timer;

  late MoneyStore _store;
  void Function(String because) _onSignInEnded = (_) {};

  /// What the server has, as far as this phone knows. It is always about the money in the store.
  Saved _saved = Saved();

  /// The last money that was saved as a whole, to go back to.
  late MyMoney _base;
  Saved _baseSaved = Saved();

  /// New entries that the server may not have yet, by their id. Null for one that the person deleted again.
  final _waiting = <String, Entry?>{};

  /// Whether anything else than new entries is on its way.
  bool _hasOther = false;
  bool _isOffline = false;

  /// From the first time the tabs are shown. The setup needs internet anyway and says so itself.
  bool _isOpen = false;
  bool _isCatchingUp = false;

  /// Until all emails of someone who just connected Gmail are read. What is found is shown as it comes.
  bool _isFirstReading = false;

  /// Writes to the phone, one after the other.
  Future<void> _writing = Future.value();

  late final _queue = SaveQueue(onDone: _allSaved, onRefused: _refused, onNoInternet: _dropQueue);

  MyMoney get shown => _store.now;
  void show(MyMoney money) => _store.show(money);

  /// Also for an entry that a question holds back.
  String? accountOfEntry(String id) => _saved.entries[id]?.account;

  void follow(MoneyStore store, {required void Function(String because) onSignInEnded}) {
    _store = store..onChange = _changed;
    _base = store.now;
    _onSignInEnded = onSignInEnded;
  }

  // Loading

  /// Everything the server has now.
  Future<(Tables, MyMoney)> load() async {
    await _queue.flush();
    final tables = await loadTables(_calls);
    return (tables, _take(tables));
  }

  /// What this phone kept, so that Sumbeam opens at once. Null when there is nothing.
  Future<MyMoney?> readCopy() async {
    final kept = await _copy.read('${_names}money');
    if (kept == null) return null;
    final money = _take(Tables.fromKept(jsonDecode(kept) as Row));
    final waiting = await _copy.read('${_names}waiting');
    if (waiting != null) {
      for (final MapEntry(key: id, value: entry) in (jsonDecode(waiting) as Row).entries) {
        _waiting[id] = entry == null ? null : EntryText.fromKept(entry as Row);
      }
    }
    // They may be from an earlier try whose answer got lost, so they are compared with the server first.
    _isOffline = _waiting.isNotEmpty;
    return _withWaiting(money);
  }

  /// Shows what is new, new emails included. It says so when there is no internet.
  ///
  /// The [isFirst] time after connecting Gmail, every account that is found is added right away. True once that is done.
  Future<bool> catchUp({bool isFirst = false}) async {
    _isOpen = true;
    if (isFirst) _store.isUpdating = _isFirstReading = true;
    if (_isCatchingUp) return false;
    _isCatchingUp = true;
    _timer?.cancel();
    try {
      await _showNewest();
      await _readEmails();
    } on SignInEnded catch (ended) {
      _ended(ended);
    } on ServerProblem catch (problem) {
      if (problem.canTryLater && !_isOffline) _goOffline();
    } finally {
      _isCatchingUp = false;
    }
    if (_isOffline && _calls.isSignedIn) {
      _timer?.cancel();
      _timer = Timer(_nextPause, catchUp);
      _nextPause = _nextPause * 2 > _longestPause ? _longestPause : _nextPause * 2;
    } else if (_isFirstReading && _calls.isSignedIn) {
      _timer?.cancel();
      _timer = Timer(_longestPause, catchUp);
    }
    return !_isFirstReading;
  }

  Future<void> _readEmails() async {
    if (_isFirstReading) await _addFound();
    final read = await _readNewEmails(onSome: () => _isFirstReading ? _showSome() : Future.value());
    if (read.hasNew) await _showNewest();
    if (!_isFirstReading) return;
    await _addFound();
    if (!read.isDone) return;
    _store.isUpdating = _isFirstReading = false;
    final works = shown.sourceOf(SourceKind.gmail).isWorking;
    if (works && !shown.accounts.any((account) => account.isFromMessages)) {
      _store.say('No bank emails in this Gmail. You can add accounts yourself, or use SMS.');
    }
  }

  Future<void> _showSome() async {
    await _showNewest();
    await _addFound();
  }

  /// Adds the accounts their emails are about. The person says later which ones aren't theirs.
  Future<void> _addFound() async {
    // Someone who can still undo something keeps that. The accounts are there again the next time.
    if (_isOffline || _store.canUndo) return;
    final next = _store.now.withFoundAccounts;
    if (identical(next, _store.now)) return;
    _store.change(next);
    await _showNewest();
  }

  /// Someone who just changed something keeps seeing that, and can still undo it. Then this waits, unless [atOnce].
  Future<void> _showNewest({bool atOnce = false}) async {
    for (var tries = 0; tries < 3; tries++) {
      await _queue.flush();
      final before = _store.now;
      final tables = await loadTables(_calls);
      if (!_calls.isSignedIn) return;
      if (!identical(_store.now, before) || !_queue.isEmpty) continue;
      if (_store.canUndo && !atOnce) break;
      final money = _take(tables);
      final all = _withWaiting(money);
      _isOffline = false;
      _nextPause = _pause;
      _store.show(all);
      _keep(tables);
      if (_waiting.isEmpty) return;
      _send(changesBetween(money, all, _saved, now: DateTime.now()));
      await _queue.flush();
      return _store.say('Everything is saved now');
    }
    _timer?.cancel();
    _timer = Timer(_pause, catchUp);
  }

  /// From now on, changes are about this money.
  MyMoney _take(Tables tables) {
    final money = readMoney(tables, today: dhakaDay(DateTime.now()));
    _saved = Saved.from(tables, money);
    _setBase(money);
    return money;
  }

  void _setBase(MyMoney money) {
    _base = money;
    _baseSaved = _saved.copy();
    _hasOther = false;
  }

  /// The server may have an entry already, if only its answer got lost.
  MyMoney _withWaiting(MyMoney money) {
    var all = money;
    for (final MapEntry(key: id, value: entry) in _waiting.entries) {
      final there = all.entries.where((e) => e.id == id).firstOrNull;
      if (entry == null) {
        if (there != null) all = all.withoutEntry(there);
      } else if (there == null) {
        all = all.withEntry(entry);
      } else if (jsonEncode(there.toKept()) != jsonEncode(entry.toKept())) {
        all = all.withChanged(there, entry);
      }
    }
    return all;
  }

  // Saving

  /// The store calls this after every tap that changed something.
  void _changed(MyMoney before, MyMoney after) {
    if (_isOffline) return _changedOffline(before, after);
    final extra = _extraWork(before, after);
    final changes = changesBetween(before, after, _saved, now: DateTime.now());
    if (changes.isEmpty && extra.isEmpty) return;
    if (extra.isNotEmpty || !_noteNewEntries(changes, after)) _hasOther = true;
    _send(changes, extra: extra);
    if (_isOpen &&
        (_hasAddedOrRemoved(before, after) || _hasRegrouped(before, after) || _hasJoinedShops(before, after))) {
      unawaited(catchUp());
    }
  }

  /// Compares with what the server has, because nothing since then was sent.
  void _changedOffline(MyMoney before, MyMoney after) {
    final changes = changesBetween(_base, after, _saved.copy(), now: DateTime.now());
    if (_extraWork(before, after).isEmpty && _noteNewEntries(changes, after)) return;
    // A moment later, so that what the screen says about the tap doesn't come after this.
    scheduleMicrotask(() {
      _store.show(before);
      _store.say('That needs internet, so it’s back to how it was.');
    });
  }

  /// Saves one change right now, and ends when it is saved.
  Future<void> saveNow(MyMoney before, MyMoney after) {
    _send(changesBetween(before, after, _saved, now: DateTime.now()), extra: _extraWork(before, after));
    return _queue.flush();
  }

  void _send(List<Change> changes, {List<String> extra = const []}) => _queue.add(() async {
    if (changes.isNotEmpty) await _calls.post('/rest/v1/rpc/save_changes', {'changes': changes});
    for (final path in extra) {
      await _calls.post('/functions/v1/$path');
    }
  });

  /// What our functions have to do besides saving.
  static List<String> _extraWork(MyMoney before, MyMoney after) => [
    if (_hasTurnedOff(SourceKind.gmail, before, after)) 'gmail/disconnect',
    if (_hasTurnedOff(SourceKind.sms, before, after)) 'sms/stop',
    if (_hasAddedOrRemoved(before, after) || _hasRegrouped(before, after) || _hasJoinedShops(before, after))
      'gmail/rebuild',
  ];

  static bool _hasTurnedOff(SourceKind kind, MyMoney before, MyMoney after) =>
      before.sourceOf(kind).state != SourceState.turnedOff && after.sourceOf(kind).state == SourceState.turnedOff;

  /// The messages about a new account were waiting for it. The questions about a removed one go, and come back with
  /// Undo.
  static bool _hasAddedOrRemoved(MyMoney before, MyMoney after) {
    final old = {for (final account in before.accounts) account.mark};
    final now = {for (final account in after.accounts) account.mark};
    return old.length != now.length || !old.containsAll(now);
  }

  /// An answer about two shop names was given or taken back, so their payments get one name or two again (C31).
  static bool _hasJoinedShops(MyMoney before, MyMoney after) {
    final old = {for (final q in before.questions) q.id: q.given};
    return after.questions.any((q) => q.answers.any((a) => a.joinsShops) && !identical(old[q.id], q.given));
  }

  /// Whether messages now belong to another account, or their amounts mean something else.
  static bool _hasRegrouped(MyMoney before, MyMoney after) {
    final old = {for (final account in before.accounts) account.mark: account};
    return after.accounts.any((account) {
      final was = old[account.mark];
      return was != null && (was.kind != account.kind || was.merged.length != account.merged.length);
    });
  }

  /// Notes the new entries these changes are about, on the phone too. False when there is anything else among them.
  bool _noteNewEntries(List<Change> changes, MyMoney after) {
    final ids = {
      ..._waiting.keys,
      for (final change in changes)
        if (change.table == 'entries') change.row['id']! as String,
    };
    bool isAboutNew(Change change) => switch (change.table) {
      'entries' || 'shops' || 'categories' => true,
      'corrections' || 'entry_categories' => ids.contains(change.row['entry_id']),
      'balances' => change.row['source'] == 'worked_out',
      _ => false,
    };
    if (ids.isEmpty || !changes.every(isAboutNew)) return false;
    for (final id in ids) {
      _waiting[id] = after.entries.where((e) => e.id == id).firstOrNull;
    }
    _keepWaiting();
    return true;
  }

  /// Everything got through, so there is nothing left that could be lost.
  void _allSaved() {
    _setBase(_store.now);
    if (_waiting.isNotEmpty) {
      _waiting.clear();
      _keepWaiting();
    }
    if (!_isOpen) return;
    // The copy on this phone follows when the person has stopped tapping for a while.
    _timer?.cancel();
    _timer = Timer(_pause, () async {
      try {
        final tables = await loadTables(_calls);
        if (_queue.isEmpty && _calls.isSignedIn) _keep(tables);
      } on ServerProblem {
        // The older copy stays.
      }
    });
  }

  Future<void> _refused(ServerProblem problem) async {
    if (problem is SignInEnded) return _ended(problem);
    _waiting.clear();
    _keepWaiting();
    try {
      final (_, money) = await load();
      _store.show(money);
      _store.say('That couldn’t be saved, so it’s back to how it was.');
    } on ServerProblem {
      _store.say('That couldn’t be saved. Close Sumbeam and open it again.');
    }
  }

  // Without internet

  /// The queue asks this when nothing gets through. In the setup it has to wait and try again by itself.
  bool _dropQueue() {
    if (!_isOpen) return false;
    _goOffline();
    return true;
  }

  void _goOffline() {
    _isOffline = true;
    _saved = _baseSaved.copy();
    if (_hasOther) {
      _hasOther = false;
      _store.show(_withWaiting(_base));
      _store.say('That needs internet, so it’s back to how it was.');
    } else if (_waiting.isEmpty) {
      _store.say('No internet. You can still look around and add entries.');
    } else {
      _store.say('Kept on this phone. It’s saved in your account when there’s internet.');
      _keepWaiting();
    }
    _timer?.cancel();
    if (!_isCatchingUp) _timer = Timer(_pause, catchUp);
  }

  // On this phone

  void _keep(Tables tables) => _write('${_names}money', () => jsonEncode(tables.toKept()));

  void _keepWaiting() =>
      _write('${_names}waiting', () => jsonEncode(_waiting.map((id, e) => MapEntry(id, e?.toKept()))));

  void _write(String name, String Function() text) {
    _writing = _writing.then((_) async {
      if (!_calls.isSignedIn) return;
      final isKept = await _copy.write(name, text());
      if (!isKept && _isOffline && _waiting.isNotEmpty) {
        _store.say('Not saved yet. Keep Sumbeam open until you have internet.');
      }
    });
  }

  // Leaving

  /// Ends when everything is saved, or throws why it can't be.
  Future<void> saveAll() async {
    if (_isOffline) await _showNewest(atOnce: true);
    await _queue.flush();
    if (_isOffline) throw ServerProblem.noInternet;
  }

  Future<void> forget() async {
    _timer?.cancel();
    _store.isUpdating = _isFirstReading = false;
    _queue.forget();
    _waiting.clear();
    _saved = Saved();
    _baseSaved = Saved();
    _hasOther = false;
    _isOffline = false;
    _isOpen = false;
    _writing = _writing.then((_) => _copy.forget());
    await _writing;
  }

  void _ended(SignInEnded ended) {
    unawaited(forget());
    _onSignInEnded(ended.message);
  }
}
