import 'dart:async';

import '../kept/phone_copy_kind.dart';
import '../loading/rows.dart';
import '../money/account.dart';
import '../money/changes.dart';
import '../money/money_store.dart';
import '../money/my_money.dart';
import '../money/source.dart';
import '../saving/change.dart';
import '../saving/money_keeper.dart';
import '../settings/settings.dart';
import '../settings/signed_in_phone.dart';
import 'email_sign_in.dart';
import 'email_start.dart';
import 'google_page.dart';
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
    Map<String, String>? fromGoogle,
  }) : _fromGoogle = fromGoogle ?? takeGoogleAnswer();

  final ServerCalls _calls;
  late final _email = EmailSignIn(_calls);

  /// How long to wait before asking the server again whether something arrived.
  final Duration _pause;

  /// Google lets an app read about 100 emails a minute. After that, the server says so and this waits before going on.
  Duration get _gmailPause => _pause * 4;

  /// How often in a row it waits without a single email read.
  static const _mostPauses = 10;

  /// What Google answered, when the person is just back from its page.
  Map<String, String> _fromGoogle;

  final PhoneCopy _copy;
  late final _keeper = MoneyKeeper(_calls, _copy, readNewEmails: _readNewEmails, pause: _pause * 3);

  @override
  bool get isSignedIn => _calls.isSignedIn;

  @override
  void follow(MoneyStore store, {required void Function(String because) onSignInEnded}) =>
      _keeper.follow(store, onSignInEnded: onSignInEnded);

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
    await _email.signOut();
  }

  @override
  Future<void> deleteAccount() async {
    await _calls.post('/functions/v1/account/delete');
    await _keeper.forget();
    _calls.forgetSignIn();
  }

  // Loading

  @override
  Future<MyMoney> open() async => await _keeper.readCopy() ?? await loadMoney();

  @override
  Future<MyMoney> loadMoney() async {
    final (_, money) = await _keeper.load();
    if (money.accounts.isNotEmpty) return money;
    final next = money.withAccount(const Account(name: 'Cash', kind: AccountKind.cash, amount: null));
    await _keeper.saveNow(money, next);
    return (await _keeper.load()).$2;
  }

  @override
  Future<bool> catchUp({bool isFirst = false}) => _keeper.catchUp(isFirst: isFirst);

  // Gmail

  @override
  Future<GmailAnswer> connectGmail({StartChoice? start}) async {
    await _keeper.saveAll();
    final address = switch (await _calls.post('/functions/v1/gmail/start', {'choice': ?start?.name})) {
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

  EmailStart? _startFrom(Object? answer) {
    if (answer case {'start': {'choice': final String choice, 'day': final String day, 'older': final Row? older}}) {
      int count(String name) => older?[name] as int? ?? 0;
      return EmailStart(
        StartChoice.values.byName(choice),
        DateTime.parse('${day}T00:00:00Z'),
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
