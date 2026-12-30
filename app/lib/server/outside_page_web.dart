import 'dart:async';

import 'package:web/web.dart';

const Future<Map<String, String>> Function(Uri address) openOutsidePage = _openOutside;

/// The web app comes back to the site's own address.
const String? signInReturn = null;

// ignore: unnecessary_nullable_for_final_variable_declarations, so both files promise the same
const Future<Map<String, String>> Function(Uri address)? openSignInPage = _openSignIn;

/// The answer loads Sumbeam again from the start, so this only ends, with nothing, after the browser's Back button.
Future<Map<String, String>> _openSignIn(Uri address) async {
  await _open(address);
  return const {};
}

Future<Map<String, String>> _openOutside(Uri address) async {
  await _open(address);
  return const {};
}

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

/// A link to add a new device (`#add=…`), which a phone's camera opened. Taken away from the address at once, so it
/// works only one time.
String takeAddLink() {
  final fragment = Uri.base.fragment;
  if (!fragment.startsWith('add=')) return '';
  window.history.replaceState(null, '', Uri.base.path);
  return fragment;
}
