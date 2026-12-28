import 'package:flutter/services.dart';

/// The iPhone app can't connect Gmail yet: Google's answer goes back to the web app.
const Future<void> Function(Uri address)? openOutsidePage = null;

/// Where Apple's or Google's sign-in page sends the person back to. The server must list it as allowed.
// ignore: unnecessary_nullable_for_final_variable_declarations, so both files promise the same
const String? signInReturn = 'app.sumbeam://signed-in';

// ignore: unnecessary_nullable_for_final_variable_declarations, so both files promise the same
const Future<Map<String, String>> Function(Uri address)? openSignInPage = _openSignIn;

const _channel = MethodChannel('app.sumbeam/sign-in');

/// Opens the page in the iPhone's own sign-in window (AppDelegate.swift) and gives back what came behind
/// [signInReturn]. Empty when the person closed the window.
Future<Map<String, String>> _openSignIn(Uri address) async {
  final String? back;
  try {
    back = await _channel.invokeMethod<String>('open', {'address': '$address', 'scheme': 'app.sumbeam'});
  } on PlatformException {
    // Then it says that the sign-in didn't finish.
    return const {'error': 'window_failed'};
  }
  if (back == null) return const {};
  final uri = Uri.parse(back);
  // Supabase puts a problem behind # and a code behind ?.
  final all = {...Uri.splitQueryString(uri.fragment), ...uri.queryParameters};
  return {
    for (final name in ['code', 'error', 'error_code']) name: ?all[name],
  };
}

Map<String, String> takeOutsideAnswer() => const {};

String takeAddLink() => '';
