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
    JSFunction match,
  });
}

String _read(String text, String receivedAt) => jsonEncode(read(text, DateTime.parse(receivedAt).toUtc()));

String _explain(String text, String receivedAt) => jsonEncode(explain(text, DateTime.parse(receivedAt).toUtc()));

/// Turns one Gmail message into what may be saved. `text` and `result` are missing when nothing should be kept.
String _email(String gmailMessage, String receivedAt) {
  final message = jsonDecode(gmailMessage) as Map<String, Object?>;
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

String _match(String messages, String accounts) {
  List<Map<String, Object?>> rows(String json) => (jsonDecode(json) as List<Object?>).cast();
  return jsonEncode(
    match(rows(messages).map(Message.fromJson).toList(), rows(accounts).map(Account.fromJson).toList()),
  );
}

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
    match: _toJs(_match),
  );
}
