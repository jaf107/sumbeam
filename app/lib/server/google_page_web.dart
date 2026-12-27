import 'dart:async';

import 'package:web/web.dart';

/// Leaves Sumbeam for Google's page. Google's answer loads Sumbeam again from the start, so this only ends when the
/// person comes back with the browser's Back button.
Future<void> openGooglePage(Uri address) async {
  window.location.assign('$address');
  await const EventStreamProvider<Event>('pageshow').forTarget(window).first;
}

/// What Google put behind our address, and takes it away there, so it isn't in the browser's history.
Map<String, String> takeGoogleAnswer() {
  final address = Uri.base;
  final answer = {
    for (final name in ['code', 'state', 'error']) name: ?address.queryParameters[name],
  };
  if (answer.isNotEmpty) window.history.replaceState(null, '', address.path);
  return answer;
}
