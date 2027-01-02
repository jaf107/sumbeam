import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart';

/// Opens the browser's own page for picking a file, and gives its text. Null when the person picks none.
///
/// Not with the plugin the phones use: it asks for the file at an address, which our rules for the page forbid
/// (`web/_headers`).
Future<String?> pickWithDevice() {
  final picked = Completer<String?>();
  final input = HTMLInputElement()..type = 'file';
  input.onchange = (Event _) {
    final file = input.files?.item(0);
    picked.complete(file?.text().toDart.then((text) => text.toDart));
  }.toJS;
  input.oncancel = (Event _) {
    picked.complete(null);
  }.toJS;
  input.click();
  return picked.future;
}
