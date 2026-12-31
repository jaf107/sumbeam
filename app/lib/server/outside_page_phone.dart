import 'package:flutter/services.dart';

/// Opens Google's page for Gmail in Apple's sign-in window. Google sends its answer to the address in `redirect_uri`
/// (`lib/local/google_keys.dart`), which closes the window.
const Future<Map<String, String>> Function(Uri address) openOutsidePage = _openSignIn;

/// Where Apple's or Google's sign-in page sends the person back to. The server must list it as allowed.
// ignore: unnecessary_nullable_for_final_variable_declarations, so both files promise the same
const String? signInReturn = 'app.sumbeam://signed-in';

// ignore: unnecessary_nullable_for_final_variable_declarations, so both files promise the same
const Future<Map<String, String>> Function(Uri address)? openSignInPage = _openSignIn;

const _channel = MethodChannel('app.sumbeam/sign-in');

/// Opens the page in the iPhone's or Mac's own sign-in window (AppDelegate.swift) and gives back what came behind
/// [signInReturn]. Empty when the person closed the window.
Future<Map<String, String>> _openSignIn(Uri address) async {
  // Google's own page comes back to the app's reversed Google id; every other page to `app.sumbeam`.
  final to = Uri.tryParse(address.queryParameters['redirect_uri'] ?? '')?.scheme ?? '';
  final scheme = to.isEmpty || to.startsWith('http') ? 'app.sumbeam' : to;
  final String? back;
  try {
    back = await _channel.invokeMethod<String>('open', {'address': '$address', 'scheme': scheme});
  } on PlatformException {
    // Then it says that the sign-in didn't finish.
    return const {'error': 'window_failed'};
  }
  if (back == null) return const {};
  final uri = Uri.parse(back);
  // Supabase puts a problem behind # and a code behind ?.
  final all = {...Uri.splitQueryString(uri.fragment), ...uri.queryParameters};
  return {
    for (final name in ['code', 'state', 'error', 'error_code']) name: ?all[name],
  };
}

Map<String, String> takeOutsideAnswer() => const {};

String takeAddLink() => '';
