import 'server.dart';
import 'server_calls.dart';

/// Signing in with a 6-digit code sent by email. There is no password that could leak.
class EmailSignIn {
  const EmailSignIn(this._calls);

  final ServerCalls _calls;

  Future<void> sendCode(String email, {bool forThisAccount = false}) => _explained(() async {
    if (forThisAccount) {
      await _calls.put('/auth/v1/user', {'email': email});
    } else {
      await _calls.postSignedOut('/auth/v1/otp', {'email': email, 'create_user': true});
    }
  });

  Future<SignedIn> checkCode(String email, String code, {bool forThisAccount = false}) => _explained(() async {
    final answer = await _calls.postSignedOut('/auth/v1/verify', {
      'type': forThisAccount ? 'email_change' : 'email',
      'email': email,
      'token': code,
    });
    _calls.startSignIn(answer);
    return _who();
  });

  /// Everyone gets a cash account at once, so that alone doesn't mean they used Sumbeam before.
  Future<SignedIn> _who() async {
    final found = await Future.wait([
      _calls.get('/rest/v1/accounts?select=id&type=neq.cash&limit=1'),
      _calls.get('/rest/v1/entries?select=id&limit=1'),
    ]);
    if (found case [[], []]) return const SignedIn(isNew: true);
    return SignedIn(isNew: false, hasGmail: await _hasGmail());
  }

  Future<bool> _hasGmail() async => switch (await _calls.get('/functions/v1/gmail/status')) {
    {'connection': {'last_error': final Object? problem}} => problem != 'reconnect',
    _ => false,
  };

  /// Ends the sign-in on this phone only.
  Future<void> signOut() async {
    try {
      await _calls.post('/auth/v1/logout?scope=local');
    } on SignInEnded {
      // It had ended already.
    } finally {
      _calls.forgetSignIn();
    }
  }

  Future<T> _explained<T>(Future<T> Function() ask) async {
    try {
      return await ask();
    } on ServerSaidNo catch (no) {
      throw switch (no.why) {
        'otp_expired' => const ServerProblem(
          'That code isn’t right, or it’s too old. Use the one in the newest email.',
        ),
        'over_email_send_rate_limit' || 'over_request_rate_limit' => const ServerProblem(
          'That was a lot of tries. Wait a few minutes, then try again.',
        ),
        'email_address_invalid' ||
        'validation_failed' => const ServerProblem('That email address doesn’t look right. Check it and try again.'),
        'email_exists' => const ServerProblem('That email already belongs to another Sumbeam account.'),
        _ => no,
      };
    }
  }
}
