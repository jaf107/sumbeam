import '../local/device_calls.dart';
import '../settings/settings.dart';
import 'server.dart';
import 'server_calls.dart';

/// Whether the person who just signed in used Sumbeam before.
///
/// Everyone gets a cash account at once, so that alone doesn't mean they did.
Future<SignedIn> whoSignedIn(ServerCalls calls, {SignIn? justConnected}) async {
  final found = await Future.wait([
    calls.get('/rest/v1/accounts?select=id&type=neq.cash&limit=1'),
    calls.get('/rest/v1/entries?select=id&limit=1'),
  ]);
  // A device that keeps nothing yet, of someone whose data waits for the move or for sync, opens Home. Setting up here
  // would make a second of everything.
  if (found case [[], []] when calls is! DeviceCalls || !await calls.dataWaits()) return const SignedIn(isNew: true);
  return SignedIn(isNew: false, hasGmail: await _hasGmail(calls), justConnected: justConnected);
}

Future<bool> _hasGmail(ServerCalls calls) async => switch (await calls.get('/functions/v1/gmail/status')) {
  {'connection': {'last_error': final Object? problem}} => problem != 'reconnect',
  _ => false,
};
