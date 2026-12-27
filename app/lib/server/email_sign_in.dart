import 'server.dart';
import 'server_calls.dart';
import 'who_signed_in.dart';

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
    return whoSignedIn(_calls);
  });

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
