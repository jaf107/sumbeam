import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sumbeam_reader/sumbeam_reader.dart';

import '../loading/rows.dart';
import '../server/server.dart';
import '../server/server_calls.dart';
import 'device_calls.dart';
import 'device_tables.dart';
import 'gmail_reader.dart';
import 'google_keys.dart';
import 'rebuild_on_device.dart';
import 'statements.dart';

const _dhaka = Duration(hours: 6);
const _keepText = Duration(days: 90); // as in the clean-up

/// Gmail on this device, answering what `server/routes.ts` answers. The device keeps Google's long key. The apps get and
/// renew it straight from Google ([GoogleKeys]); the web asks the server to swap it (`/pass`). No server sees an email.
class DeviceGmail {
  DeviceGmail(this._tables, this._state, this._calls, this._http, this._google);

  final DeviceTables _tables;
  final Row _state;
  final DeviceCalls _calls;
  final http.Client _http;

  /// Null on the web, which asks our server.
  final GoogleKeys? _google;

  /// Marks a key the apps got from Google themselves. A key without it came through our server's Google client.
  static const _appKey = 'ios';

  /// Null when Gmail isn't connected.
  Row? get _gmail => _state['gmail'] as Row?;

  Future<Object?> answer(String path, Row asked) async {
    switch (path) {
      case 'POST /start':
        // The start is needed again when the person comes back.
        _state['asked'] = {'choice': asked['choice'], 'day': asked['day']};
        final google = _google;
        if (google == null) return _calls.askServer('/functions/v1/gmail/start', asked);
        final started = await google.start();
        // Kept in the locked copy until Google's answer comes back.
        (_state['asked']! as Row).addAll({'verifier': started.verifier, 'state': started.state});
        return {'url': '${started.url}'};
      case 'POST /finish':
        return _finish(asked);
      case 'GET /status':
        final g = _gmail;
        return {
          'connection': g == null
              ? null
              : {'email': g['email'], 'synced_to': g['syncedTo'], 'last_error': g['lastError']},
        };
      case 'GET /start-day':
        return {'start': _startStatus()};
      case 'GET /older':
        return {'count': await _countOlder(_readStart(asked)?.from ?? (throw badRequest))};
      case 'POST /start-day':
        final start = _readStart(asked) ?? (throw badRequest);
        final older = await _countOlder(start.from);
        _gmail!
          ..['choice'] = start.choice
          ..['from'] = _text(start.from)
          ..['unfinished'] = _gmail!['unfinished'] == true || older > 0;
        return {'start': _startStatus()};
      case 'POST /read-again':
        final start = _readStart({...asked, 'choice': 'day'}) ?? (throw badRequest);
        final g = _connected();
        final floor = _latest(start.from, _at(g['from']));
        if (_at(g['syncedTo']) case final synced? when synced.isAfter(floor)) g['syncedTo'] = _text(floor);
        g['unfinished'] = true;
        return {'start': _startStatus()};
      case 'POST /sync':
        return {'result': _gmail == null ? 'not_connected' : await _sync()};
      case 'POST /rebuild':
        rebuildOnDevice(_tables);
        return {'ok': true};
      case 'GET /message':
        return await _why(asked['id']);
      case 'POST /bill-password':
        final card = '${asked['card']}';
        final opened = await openWithPassword(_tables, _calls.kept, card, '${asked['password']}');
        if (opened) rebuildOnDevice(_tables);
        return {'opened': opened};
      case 'POST /forget-password':
        _calls.kept.remove(billPasswordKey('${asked['card']}'));
        return {'ok': true};
      case 'GET /statement':
        final statement = _tables.find('card_statements', {'id': asked['id']});
        if (statement == null) return {'pdf': null};
        return {'pdf': statement['pdf'], 'password': await passwordFor(_tables, _calls.kept, statement)};
      case 'POST /disconnect':
        // Kept as "to revoke" until Google says the key is ended, so it never stays usable without anyone knowing.
        // In the apps, a key from our server's Google client is never ended: that could end the server's reading too.
        if (_gmail?['refreshToken'] case final String token when _google == null || _gmail?['client'] == _appKey) {
          _state[toRevoke] = token;
        }
        _state.remove('gmail');
        await revokeWaiting(_state, _http);
        return {'ok': true};
    }
    throw const ServerSaidNo(404, 'not_found');
  }

  Row _connected() => _gmail ?? (throw const ServerSaidNo(404, 'not_connected'));

  Future<Object?> _finish(Row asked) async {
    final got =
        await _fromGoogle(asked) ?? await _calls.askServer('/functions/v1/gmail/finish', {...asked, 'keep': 'device'});
    if (got case {'email': final String email, 'refreshToken': final String token}) {
      final was = _gmail;
      final start = _readStart(_state.remove('asked') as Row? ?? const {}) ?? _readStart({'choice': 'quarter'})!;
      final same = was?['email'] == email;
      _state['gmail'] = {
        'email': email,
        'refreshToken': token,
        'choice': start.choice,
        'from': _text(start.from),
        'syncedTo': same ? was!['syncedTo'] : null,
        'coveredFrom': same ? was!['coveredFrom'] : null,
        'unfinished': true,
        if (_google != null) 'client': _appKey,
      };
      return {'ok': true};
    }
    throw ServerProblem.noInternet;
  }

  /// In the apps: swaps Google's answer for the key right at Google. Null on the web.
  Future<Row?> _fromGoogle(Row asked) async {
    final google = _google;
    if (google == null) return null;
    final started = _state['asked'] as Row?;
    final verifier = started?['verifier'];
    // Only the answer to the page this device opened, so a link from someone else can't connect their Gmail here.
    if (verifier is! String || asked['state'] != started!['state'] || asked['code'] is! String) {
      throw const ServerSaidNo(400, 'expired');
    }
    final got = await google.finish(asked['code']! as String, verifier);
    _access = got.access;
    _accessEnds = got.ends.subtract(const Duration(minutes: 1));
    return {'email': got.email, 'refreshToken': got.refreshToken};
  }

  String? _access;
  DateTime _accessEnds = DateTime(0);

  Future<String> _accessToken() async {
    if (_access case final access? when DateTime.now().isBefore(_accessEnds)) return access;
    if (_google case final google?) {
      final g = _connected();
      // A key from our server's Google client can't be renewed by the apps' client.
      if (g['client'] != _appKey) throw GmailReconnect();
      final got = await google.renew(g['refreshToken']! as String);
      _accessEnds = got.ends.subtract(const Duration(minutes: 1));
      return _access = got.access;
    }
    try {
      final got = await _calls.askServer('/functions/v1/gmail/pass', {'refreshToken': _connected()['refreshToken']});
      if (got case {'access': final String access, 'expiresAt': final String ends}) {
        _accessEnds = DateTime.parse(ends).subtract(const Duration(minutes: 1));
        return _access = access;
      }
      throw ServerProblem.noInternet;
    } on ServerSaidNo catch (no) {
      if (no.why == 'reconnect') throw GmailReconnect();
      rethrow;
    }
  }

  GmailReader get _reader => GmailReader(_accessToken, _http);

  Future<Row> _sync() async {
    final g = _gmail!;
    final now = _tables.now();
    final seen = {
      for (final m in _tables['messages'])
        if (m['channel'] == 'email' || m['channel'] == 'sms') m['external_id']! as String,
    };
    final GmailRun run;
    try {
      run = await _reader.fetch(
        start: _at(g['from'])!,
        syncedTo: _at(g['syncedTo']),
        coveredFrom: _at(g['coveredFrom']),
        seen: seen,
        now: now,
      );
    } on GmailReconnect {
      g['lastError'] = 'reconnect';
      throw const ServerSaidNo(409, 'reconnect');
    } on GmailProblem {
      g['lastError'] = 'failed';
      throw ServerProblem.noInternet;
    }
    final statements = <(NewEmail, String)>[];
    for (final e in run.emails) {
      final id = saveMessage(
        _tables,
        channel: e.channel,
        sender: e.sender,
        senderName: e.senderName,
        externalId: e.id,
        receivedAt: e.receivedAt,
        text: e.text,
        result: e.result,
        keepText: now.difference(e.receivedAt) <= _keepText,
      );
      if (e.pdf != null && id != null) statements.add((e, id));
    }
    for (final (e, id) in statements) {
      // A file Gmail no longer has, or one that can't be fetched now, leaves the email as it was read.
      final pdf = await _reader.attachment(e.id, e.pdf!).catchError((Object _) => null);
      if (pdf == null) continue;
      await keepStatement(
        _tables,
        _calls.kept,
        message: id,
        pdf: pdf,
        sender: e.sender,
        emailText: e.text,
        receivedAt: e.receivedAt,
      );
    }
    if (run.emails.isNotEmpty) rebuildOnDevice(_tables);
    g
      ..['syncedTo'] = _text(run.syncedTo)
      ..['coveredFrom'] = _text(run.coveredFrom)
      ..['checkedAt'] = _text(now)
      ..['unfinished'] = run.more
      ..['lastError'] = null;
    return {'saved': run.emails.length, 'more': run.more, 'read': run.read, 'limited': run.limited};
  }

  /// How many emails from before the ones already read a new start would add.
  Future<int> _countOlder(DateTime from) async {
    final covered = _at(_connected()['coveredFrom']);
    if (covered == null || !from.isBefore(covered)) return 0;
    final listed = await _reader.list(await _accessToken(), from, covered);
    final known = {for (final m in _tables['messages']) m['external_id']};
    return listed.where((id) => !known.contains(id)).length;
  }

  Row? _startStatus() {
    final g = _gmail;
    if (g == null) return null;
    final day = _at(g['from'])!.add(_dhaka);
    return {
      'choice': g['choice'],
      'day': day.toIso8601String().substring(0, 10),
      'checked': g['checkedAt'],
      'reading': g['unfinished'] == true,
      // ponytail: no progress counts for going further back. Add them when the screen needs them here.
      'older': null,
    };
  }

  Future<Row> _why(Object? id) async {
    final m = _tables.find('messages', {'id': id}) ?? (throw const ServerSaidNo(404, 'not_found'));
    final at = DateTime.parse(m['received_at']! as String).toUtc();
    final about = {'channel': m['channel'], 'sender': m['sender'], 'receivedAt': _text(at)};
    if (m['body'] case final String body) {
      return {...about, 'deletedAt': null, 'gmailLink': null, ...plain(explain(body, at))! as Row};
    }
    final gone = at.add(_keepText);
    final pieces = _tables.find('readings', {'message_id': id})?['pieces'] as String?;
    return {
      ...about,
      'text': null,
      'deletedAt': gone.isAfter(DateTime.parse(m['created_at']! as String)) ? _text(gone) : null,
      'pieces': pieces == null ? <Object?>[] : jsonDecode(pieces),
      'gmailLink': m['channel'] == 'email' ? await _linkTo(m['external_id']! as String) : null,
    };
  }

  /// Asks Gmail only for the Message-ID, and keeps it nowhere. Any problem just leaves the link out.
  Future<String?> _linkTo(String gmailId) async {
    final account = _gmail?['email'];
    if (account is! String) return null;
    try {
      final messageId = await _reader.messageId(gmailId);
      return messageId == null ? null : gmailLink(account, messageId);
    } catch (_) {
      return null;
    }
  }
}

/// Saves one message and how it was read, as the server does. Null when the same one is there already.
String? saveMessage(
  DeviceTables tables, {
  required String channel,
  required String sender,
  String? senderName,
  required String externalId,
  required DateTime receivedAt,
  required String text,
  required ReadResult result,
  bool keepText = true,
}) {
  final message = tables.add('messages', {
    'channel': channel,
    'sender': sender,
    'sender_name': senderName,
    'external_id': externalId,
    'received_at': _text(receivedAt),
    'body': keepText ? text : null,
  });
  if (message == null) return null;
  tables.add('readings', {
    'message_id': message['id'],
    'result': plain(result),
    'reader_version': readerVersion,
    'pieces': keptPieces(text, receivedAt),
  });
  return message['id']! as String;
}

/// How far back emails are read, as `readStart` in `server/start_day.ts`. Null when it makes no sense.
({String choice, DateTime from})? _readStart(Row asked, [DateTime? now]) {
  final today = (now ?? DateTime.now()).toUtc();
  final here = today.add(_dhaka);
  DateTime at(int y, int m, int d) => DateTime.utc(y, m, d).subtract(_dhaka);
  final (y, m, d) = (here.year, here.month, here.day);
  switch (asked['choice']) {
    case 'month':
      return (choice: 'month', from: at(y, m, 1));
    case 'quarter':
      return (choice: 'quarter', from: at(y, m, d - 90));
    case 'year':
      return (choice: 'year', from: at(y - 1, m, d));
    case 'day':
      final day = RegExp(r'^(\d{4})-(\d\d)-(\d\d)$').firstMatch('${asked['day']}');
      if (day == null) return null;
      final from = at(int.parse(day[1]!), int.parse(day[2]!), int.parse(day[3]!));
      return from.isBefore(at(y - 3, m, d)) || from.isAfter(today) ? null : (choice: 'day', from: from);
  }
  return null;
}

DateTime? _at(Object? text) => text == null ? null : DateTime.parse(text as String).toUtc();
String _text(DateTime at) => at.toUtc().toIso8601String();
DateTime _latest(DateTime a, DateTime? b) => b == null || a.isAfter(b) ? a : b;

/// Where a Gmail key waits until Google has ended it.
const toRevoke = 'gmail-to-revoke';

/// Asks Google to end a key that Gmail was disconnected from. True when it is ended, or Google says it already was.
/// Without internet it stays, and is tried again the next time Sumbeam opens.
Future<bool> revokeWaiting(Map<String, Object?> state, http.Client client) async {
  final token = state[toRevoke];
  if (token is! String) return false;
  try {
    final answer = await client
        .post(Uri.https('oauth2.googleapis.com', '/revoke'), body: {'token': token})
        .timeout(const Duration(seconds: 10));
    final ended = answer.statusCode == 200 || (answer.statusCode == 400 && answer.body.contains('invalid_token'));
    if (ended) state.remove(toRevoke);
    return ended;
  } on Exception {
    return false;
  }
}
