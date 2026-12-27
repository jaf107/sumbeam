import 'dart:async';

import 'package:web/web.dart';

// ignore: unnecessary_nullable_for_final_variable_declarations, so both files promise the same
const Future<void> Function(Uri address)? openOutsidePage = _open;

/// Leaves Sumbeam for a page such as Google's. The answer loads Sumbeam again from the start, so this only ends when
/// the person comes back with the browser's Back button.
Future<void> _open(Uri address) async {
  window.location.assign('$address');
  await const EventStreamProvider<Event>('pageshow').forTarget(window).first;
}

/// What the other page put behind our address, and takes it away there, so it isn't in the browser's history.
Map<String, String> takeOutsideAnswer() {
  final address = Uri.base;
  final answer = {
    for (final name in ['code', 'state', 'error', 'error_code']) name: ?address.queryParameters[name],
  };
  if (answer.isNotEmpty) window.history.replaceState(null, '', address.path);
  return answer;
}
