import 'dart:async';

import '../loading/load_tables.dart';
import '../loading/read_money.dart';
import '../loading/rows.dart';
import '../money/account.dart';
import '../money/changes.dart';
import '../money/money_store.dart';
import '../money/my_money.dart';
import '../money/source.dart';
import '../saving/changes_between.dart';
import '../saving/save_queue.dart';
import '../saving/saved.dart';
import '../settings/settings.dart';
import 'email_sign_in.dart';
import 'google_page.dart';
import 'server.dart';
import 'server_calls.dart';

/// Our real server. It loads the person's money into the store, and saves every change the person makes there.
class RealServer implements Server {
  RealServer(this._calls, {this._pause = const Duration(seconds: 4), Map<String, String>? fromGoogle})
    : _fromGoogle = fromGoogle ?? takeGoogleAnswer();

  static const _firstImport = Duration(days: 90);

  final ServerCalls _calls;
  late final _email = EmailSignIn(_calls);

  /// How long to wait before asking the server again whether something arrived.
  final Duration _pause;

  /// What Google answered, when the person is just back from its page.
  Map<String, String> _fromGoogle;

  MoneyStore? _store;
  void Function(String because) _onSignInEnded = (_) {};

  /// What the server has. It is always about the money in the store.
  Saved _saved = Saved();

  late final _queue = SaveQueue(
    onWaiting: () => _store?.say('Not saved yet. Keep Sumbeam open until you have internet.'),
    onSaved: () => _store?.say('Everything is saved now'),
    onRefused: _refused,
  );

  @override
  bool get isSignedIn => _calls.isSignedIn;

  @override
  void follow(MoneyStore store, {required void Function(String because) onSignInEnded}) {
    _store = store..onChange = _save;
    _onSignInEnded = onSignInEnded;
  }

  // Signing in

  @override
  Set<SignIn> get waysIn => const {SignIn.email};

  @override
  Future<void> sendCode(String email, {bool forThisAccount = false}) =>
      _email.sendCode(email, forThisAccount: forThisAccount);

  @override
  Future<SignedIn> checkCode(String email, String code, {bool forThisAccount = false}) =>
      _email.checkCode(email, code, forThisAccount: forThisAccount);

  @override
  Future<SignedIn> signInWith(SignIn way) async => throw const ServerProblem('That way doesn’t work yet.');

  @override
  Future<void> signOut({bool evenIfUnsaved = false}) async {
    if (!evenIfUnsaved) await _queue.flush();
    _forget();
    await _email.signOut();
  }

  @override
  Future<void> deleteAccount() async {
    await _calls.post('/functions/v1/account/delete');
    _forget();
    _calls.forgetSignIn();
  }

  void _forget() {
    _queue.forget();
    _saved = Saved();
  }

  // Loading

  @override
  Future<MyMoney> loadMoney({bool addFound = false}) async {
    await _queue.flush();
    final (tables, money) = await _load();
    var next = money;
    if (money.accounts.isEmpty) {
      next = next.withAccount(const Account(name: 'Cash', kind: AccountKind.cash, amount: null));
    }
    if (addFound) {
      for (final question in money.questions) {
        if (question.answers.first.account != null) next = next.withAnswer(question.id, question.answers.first);
      }
    }
    _saved = Saved.from(tables, money);
    if (identical(next, money)) return money;
    await _send(money, next);
    return _loadAgain();
  }

  @override
  Future<void> catchUp({bool reload = true}) async {
    try {
      if (reload) await _showNewest();
      if (_store!.now.sourceOf(SourceKind.gmail).isWorking && await _readNewEmails()) await _showNewest();
    } on SignInEnded catch (ended) {
      _onSignInEnded(ended.message);
    } on ServerProblem {
      // What is on the screen stays, and the next time may work.
    }
  }

  Future<(Tables, MyMoney)> _load() async {
    final tables = await loadTables(_calls);
    return (tables, readMoney(tables, today: dhakaDay(DateTime.now())));
  }

  Future<MyMoney> _loadAgain() async {
    final (tables, money) = await _load();
    _saved = Saved.from(tables, money);
    return money;
  }

  /// Shows what the server has now, unless the person changed something while it was on its way.
  Future<void> _showNewest() async {
    await _queue.flush();
    final shown = _store!.now;
    final (tables, money) = await _load();
    if (!identical(_store!.now, shown) || !isSignedIn) return;
    _saved = Saved.from(tables, money);
    _store!.show(money);
  }

  // Saving

  /// The store calls this after every tap that changed something.
  void _save(MyMoney before, MyMoney after) {
    final send = _sending(before, after);
    if (send != null) _queue.add(send);
    // Its messages were waiting for this account, so now there are entries to show.
    if (_hasFound(before, after)) unawaited(catchUp());
  }

  Future<void> _send(MyMoney before, MyMoney after) async => await _sending(before, after)?.call();

  /// Works out right away what changed, because the next tap builds on it. Null when nothing has to be sent.
  Future<void> Function()? _sending(MyMoney before, MyMoney after) {
    final changes = changesBetween(before, after, _saved, now: DateTime.now());
    final hasFound = _hasFound(before, after);
    bool isTurnedOff(SourceKind kind) =>
        before.sourceOf(kind).state != SourceState.turnedOff && after.sourceOf(kind).state == SourceState.turnedOff;
    final (endsGmail, endsSms) = (isTurnedOff(SourceKind.gmail), isTurnedOff(SourceKind.sms));
    if (changes.isEmpty && !endsGmail && !endsSms) return null;
    return () async {
      if (changes.isNotEmpty) await _calls.post('/rest/v1/rpc/save_changes', {'changes': changes});
      if (endsGmail) await _calls.post('/functions/v1/gmail/disconnect');
      if (endsSms) await _calls.post('/functions/v1/sms/stop');
      if (hasFound) await _calls.post('/functions/v1/gmail/rebuild');
    };
  }

  /// Whether there is a new account that messages are about.
  static bool _hasFound(MyMoney before, MyMoney after) =>
      after.accounts.any((a) => a.messagesSay != null && before.accountCalled(a.name) == null);

  Future<void> _refused(ServerProblem problem) async {
    if (problem is SignInEnded) return _onSignInEnded(problem.message);
    try {
      _store!.show(await _loadAgain());
      _store!.say('That couldn’t be saved, so it’s back to how it was.');
    } on ServerProblem {
      _store!.say('That couldn’t be saved. Close Sumbeam and open it again.');
    }
  }

  // Gmail

  @override
  Future<GmailAnswer> connectGmail() async {
    await _queue.flush();
    final address = switch (await _calls.post('/functions/v1/gmail/start')) {
      {'url': final String url} => Uri.tryParse(url),
      _ => null,
    };
    // Someone who types their Google password has to be on Google's page.
    if (address == null || address.origin != 'https://accounts.google.com') throw ServerProblem.noInternet;
    await openGooglePage(address);
    return GmailAnswer.refused;
  }

  @override
  Future<GmailAnswer?> finishGmail() async {
    final answer = _fromGoogle;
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
    _fromGoogle = const {};
    return result;
  }

  @override
  Stream<EmailProgress> readEmails() async* {
    final start = DateTime.now().toUtc().subtract(_firstImport);
    var found = 0;
    yield EmailProgress(found: 0, upTo: dhakaDay(start));
    while (true) {
      final result = await _sync();
      if (result == null) {
        await Future<void>.delayed(_pause);
        continue;
      }
      found += result.saved;
      if (!result.more) break;
      if (await _calls.get('/functions/v1/gmail/status') case {'connection': {'synced_to': final String at}}) {
        final reached = DateTime.parse(at);
        final share = reached.difference(start).inMinutes / _firstImport.inMinutes;
        yield EmailProgress(found: found, upTo: dhakaDay(reached), share: share.clamp(0, 1));
      }
    }
    yield EmailProgress(found: found, upTo: dhakaDay(DateTime.now()), share: 1);
  }

  /// Whether there was anything new.
  Future<bool> _readNewEmails() async {
    var hasNew = false;
    while (true) {
      final result = await _sync();
      if (result == null) return hasNew;
      hasNew = hasNew || result.saved > 0;
      if (!result.more) return hasNew;
    }
  }

  /// Reads the next emails. Null when the server is reading them already.
  Future<({int saved, bool more})?> _sync() async => switch (await _calls.post('/functions/v1/gmail/sync')) {
    {'result': {'saved': final int saved, 'more': final bool more}} => (saved: saved, more: more),
    {'result': 'busy'} => null,
    _ => throw const ServerProblem('Gmail isn’t connected any more. Connect it again.'),
  };

  // SMS

  /// The newest SMS there was when the person got their key, so only one after that counts as the first.
  String? _lastSms;

  static const _newestSms = '/rest/v1/messages?select=id&channel=eq.sms&order=received_at.desc,id&limit=1';

  Future<String?> _findNewestSms() async => switch (await _calls.get(_newestSms)) {
    [{'id': final String id}] => id,
    _ => null,
  };

  @override
  Future<String> newSmsKey() async {
    _lastSms = await _findNewestSms();
    return switch (await _calls.post('/functions/v1/sms/key')) {
      {'key': final String key} => key,
      _ => throw ServerProblem.noInternet,
    };
  }

  @override
  Future<Account?> firstSms() async {
    for (var i = 0; i < 150; i++) {
      try {
        final newest = await _findNewestSms();
        if (newest != null && newest != _lastSms) {
          _lastSms = newest;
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
    await _queue.flush();
    var (tables, money) = await _load();
    _saved = Saved.from(tables, money);
    String? name;
    for (final row in tables['questions']) {
      if ((row['detail']! as Row)['newest'] != message) continue;
      final question = money.questions.firstWhere((q) => q.id == row['id']);
      final next = money.withAnswer(question.id, question.answers.first);
      await _send(money, next);
      money = await _loadAgain();
      name = question.answers.first.account!.name;
    }
    if (name == null) {
      final found = await _calls.get('/rest/v1/entry_messages?select=entry_id&message_id=eq.$message&limit=1');
      if (found case [{'entry_id': final String id}]) name = _saved.entries[id]?.account;
    }
    _store?.show(money);
    return name == null ? null : money.accountCalled(name);
  }
}
