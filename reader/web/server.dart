/// The same reader as the app, compiled to JavaScript for the server. Everything crosses over as JSON text.
library;

import 'dart:convert';
import 'dart:js_interop';

import 'package:sumbeam_reader/sumbeam_reader.dart';

@JS('globalThis.sumbeamReader')
external set _reader(JSObject functions);

extension type _Functions._(JSObject _) implements JSObject {
  external factory _Functions({JSFunction email, JSFunction match});
}

/// Turns one Gmail message into what may be saved. `text` is missing when nothing should be kept.
String _email(String gmailMessage, String receivedAt) {
  final message = jsonDecode(gmailMessage) as Map<String, Object?>;
  final text = maskLongNumbers(emailText(message));
  final keep = isWorthSaving(text, DateTime.parse(receivedAt).toUtc());
  return jsonEncode({'sender': emailSender(message), if (keep) 'text': text});
}

String _match(String messages, String accounts) {
  List<Map<String, Object?>> rows(String json) => (jsonDecode(json) as List<Object?>).cast();
  final result = match(rows(messages).map(Message.fromJson).toList(), rows(accounts).map(Account.fromJson).toList());
  return jsonEncode(result);
}

void main() {
  _reader = _Functions(
    email: ((JSString message, JSString receivedAt) => _email(message.toDart, receivedAt.toDart).toJS).toJS,
    match: ((JSString messages, JSString accounts) => _match(messages.toDart, accounts.toDart).toJS).toJS,
  );
}
