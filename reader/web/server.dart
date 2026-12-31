/// The same reader as the app, compiled to JavaScript for the server. Everything crosses over as JSON text.
library;

import 'dart:convert';
import 'dart:js_interop';

import 'package:sumbeam_reader/sumbeam_reader.dart';

@JS('globalThis.sumbeamReader')
external set _reader(JSObject functions);

extension type _Functions._(JSObject _) implements JSObject {
  external factory _Functions({
    int version,
    JSFunction read,
    JSFunction explain,
    JSFunction email,
    JSFunction sms,
    JSFunction ledger,
    JSFunction bankNames,
    JSFunction betterNames,
    JSFunction pairTyped,
  });
}

String _read(String text, String receivedAt) => jsonEncode(read(text, DateTime.parse(receivedAt).toUtc()));

String _explain(String text, String receivedAt) => jsonEncode(explain(text, DateTime.parse(receivedAt).toUtc()));

/// Turns one Gmail message into what may be saved. `text` and `result` are missing when nothing should be kept.
/// An SMS the person's Shortcut sent on also has `channel` and its own `receivedAt`.
String _email(String gmailMessage, String receivedAt) {
  final message = jsonDecode(gmailMessage) as Map<String, Object?>;
  if (forwardedSms(message, DateTime.parse(receivedAt).toUtc()) case final sms?) {
    final at = sms.receivedAt.toIso8601String();
    return jsonEncode({
      'channel': 'sms',
      'receivedAt': at,
      'sender': sms.sender,
      'senderName': '',
      ...jsonDecode(_sms(sms.text, at)) as Map<String, Object?>,
    });
  }
  final text = maskLongNumbers(emailText(message));
  final result = read(text, DateTime.parse(receivedAt).toUtc());
  return jsonEncode({
    'sender': emailSender(message),
    'senderName': emailSenderName(message),
    if (isWorthSaving(text, result)) ...{'text': partToKeep(text, result), 'result': result},
  });
}

/// Turns one SMS into what may be saved, in the same way as an email.
String _sms(String wholeText, String receivedAt) {
  final text = maskLongNumbers(cleanText(wholeText));
  final result = read(text, DateTime.parse(receivedAt).toUtc());
  return jsonEncode({
    if (isWorthSaving(text, result)) ...{'text': partToKeep(text, result), 'result': result},
  });
}

List<Map<String, Object?>> _rows(Object? json) => (json! as List<Object?>).cast();
Set<String> _texts(Object? json) => {...?(json as List<Object?>?)?.cast<String>()};

/// Everything the ledger needs, in one JSON text: `messages`, `accounts`, `banks`, `answeredAccounts`, `answeredParts`, `shops`,
/// `shopAnswers`, `rates`.
String _ledger(String input) {
  final json = jsonDecode(input) as Map<String, Object?>;
  return jsonEncode(
    ledger(
      _rows(json['messages']).map(Message.fromJson).toList(),
      _rows(json['accounts']).map(AccountRow.fromJson).toList(),
      banks: (json['banks'] as Map<String, Object?>? ?? {}).cast(),
      answeredAccounts: _texts(json['answeredAccounts']),
      answeredParts: _texts(json['answeredParts']),
      shops: (json['shops'] as Map<String, Object?>? ?? {}).cast(),
      shopAnswers: (json['shopAnswers'] as Map<String, Object?>? ?? {}).cast(),
      rates: dayRates(_rows(json['rates'] ?? const [])),
    ),
  );
}

String _bankNames(String rows) => jsonEncode(
  bankNames(_rows(jsonDecode(rows)).map((r) => (sender: r['sender']! as String, name: r['name']! as String))),
);

/// `accounts` as saved, and `banks` as [bankNames] gives them. Gives the accounts to rename.
String _betterNames(String input) {
  final json = jsonDecode(input) as Map<String, Object?>;
  final accounts = _rows(json['accounts']).map(
    (a) => (
      id: a['id']! as String,
      name: a['name']! as String,
      firstName: a['first_name'] as String?,
      tails: (a['tails'] as List<Object?>? ?? []).cast<String>(),
    ),
  );
  final better = betterAccountNames(accounts.toList(), (json['banks']! as Map<String, Object?>).cast());
  return jsonEncode([
    for (final b in better) {'id': b.id, 'name': b.name},
  ]);
}

/// `typed` and `read` as `shown_entries` gives them, and `accounts` with `id` and `merged_into`.
String _pairTyped(String input) {
  final json = jsonDecode(input) as Map<String, Object?>;
  final finalId = finalAccount([
    for (final a in _rows(json['accounts'])) (id: a['id']! as String, mergedInto: a['merged_into'] as String?),
  ]);
  final pairs = pairTyped(
    _rows(json['typed']).map(ShownEntry.fromJson).toList(),
    _rows(json['read']).map(ShownEntry.fromJson).toList(),
    finalId,
  );
  return jsonEncode(pairs);
}

/// Lets JavaScript call a function that takes one text and returns one.
JSFunction _oneToJs(String Function(String) work) => ((JSString input) => work(input.toDart).toJS).toJS;

/// Lets JavaScript call a function that takes two texts and returns one.
JSFunction _toJs(String Function(String, String) work) =>
    ((JSString first, JSString second) => work(first.toDart, second.toDart).toJS).toJS;

void main() {
  _reader = _Functions(
    version: readerVersion,
    read: _toJs(_read),
    explain: _toJs(_explain),
    email: _toJs(_email),
    sms: _toJs(_sms),
    ledger: _oneToJs(_ledger),
    bankNames: _oneToJs(_bankNames),
    betterNames: _oneToJs(_betterNames),
    pairTyped: _oneToJs(_pairTyped),
  );
}
