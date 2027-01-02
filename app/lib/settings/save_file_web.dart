import 'dart:js_interop';

import 'package:web/web.dart';

/// Lets the browser download a file, the same way a link to a file does.
Future<bool> saveFile(String name, String text) async {
  // The mark at the start tells spreadsheets that Bangla letters are inside.
  final type = name.endsWith('.json') ? 'application/json' : 'text/csv';
  final file = Blob(['\uFEFF$text'.toJS].toJS, BlobPropertyBag(type: '$type;charset=utf-8'));
  final address = URL.createObjectURL(file);
  HTMLAnchorElement()
    ..href = address
    ..download = name
    ..click();
  URL.revokeObjectURL(address);
  return true;
}
