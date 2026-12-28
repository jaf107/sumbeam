import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

import '../lock/kept_on_phone.dart';
import '../settings/settings.dart';
import 'outside_page.dart';
import 'server.dart';
import 'server_calls.dart';
import 'who_signed_in.dart';

/// Signing in on Google's or Apple's own page. Sumbeam never sees that password, and gets no access to Gmail.
///
/// In the web app, the person leaves Sumbeam and comes back to a page that starts from the beginning. So before leaving, this phone
/// keeps a secret, and the server only hears its fingerprint. The answer is worth nothing without the secret. Nobody
/// can send the person a link that signs them in to a stranger's account.
class OutsideSignIn {
  OutsideSignIn(this._calls, this._kept, this._answer, this._open);

  static const _startedName = 'outside-sign-in';

  final ServerCalls _calls;
  final KeptOnPhone _kept;

  /// What the other page answered, when the person is just back from it.
  Map<String, String> _answer;

  /// Opens the page, and gives back its answer at once on the iPhone. Null where Sumbeam can't open it yet.
  final Future<Map<String, String>> Function(Uri address)? _open;

  Set<SignIn>? _waysIn;

  /// The ways that are switched on at our server. Without internet, email is offered, and says what is wrong.
  Future<Set<SignIn>> waysIn() async {
    if (_open == null) return const {SignIn.email};
    if (_waysIn case final known?) return known;
    try {
      final settings = await _calls.getSignedOut('/auth/v1/settings');
      final isOn = settings is Map ? settings['external'] : null;
      return _waysIn = {
        for (final way in SignIn.values)
          if (way == SignIn.email || isOn is Map && isOn[way.key] == true) way,
      };
    } on ServerProblem {
      return const {SignIn.email};
    }
  }

  ({SignIn way, String secret, bool forThisAccount})? get _started {
    final kept = _kept.read(_startedName);
    if (kept == null) return null;
    if (jsonDecode(kept) case {
      'way': final String name,
      'secret': final String secret,
      'forThisAccount': final bool forThisAccount,
    }) {
      final way = SignIn.values.asNameMap()[name];
      if (way != null) return (way: way, secret: secret, forThisAccount: forThisAccount);
    }
    return null;
  }

  bool get isBackFromSignIn => _answer.isNotEmpty && _started?.forThisAccount == false;
  bool get _isBackFromConnecting => _answer.isNotEmpty && _started?.forThisAccount == true;

  /// Whether the answer behind our address belongs here, and not to connecting Gmail.
  bool get isBack => isBackFromSignIn || _isBackFromConnecting;

  /// Also call this before leaving for anything else, so that its answer isn't taken for ours.
  void forget() {
    _answer = const {};
    _kept.remove(_startedName);
  }

  /// Leaves for the page of [way]. With [forThisAccount] it becomes one more way into the account that is open.
  Future<void> start(SignIn way, {bool forThisAccount = false}) async {
    final open = _open;
    if (open == null) throw const ServerProblem('That works in the web app for now.');
    final secret = _unpadded(List.generate(32, (_) => Random.secure().nextInt(256)));
    final question = Uri(
      queryParameters: {
        'provider': way.key,
        'code_challenge': _unpadded((await Sha256().hash(ascii.encode(secret))).bytes),
        'code_challenge_method': 's256',
        // Someone with two Google accounts can choose, also after the wrong one.
        if (way == SignIn.google) 'prompt': 'select_account',
        if (forThisAccount) 'skip_http_redirect': 'true',
        'redirect_to': ?signInReturn,
      },
    ).query;
    final Uri address;
    if (forThisAccount) {
      final answer = await _explained(way, () => _calls.get('/auth/v1/user/identities/authorize?$question'));
      final given = answer is Map ? Uri.tryParse('${answer['url']}') : null;
      if (given == null || !_isTrusted(given)) throw ServerProblem.noInternet;
      address = given;
    } else {
      address = Uri.parse('${_calls.address}/auth/v1/authorize?$question');
    }
    _kept.write(_startedName, jsonEncode({'way': way.key, 'secret': secret, 'forThisAccount': forThisAccount}));
    final answer = await open(address);
    // Empty when the person pressed Back or closed the window.
    if (answer.isEmpty) return forget();
    _answer = answer;
  }

  /// Someone who types a password has to be on the right page.
  bool _isTrusted(Uri address) =>
      const {'https://accounts.google.com', 'https://appleid.apple.com'}.contains(address.origin) ||
      '$address'.startsWith('${_calls.address}/');

  /// Null when the person isn't just back from signing in.
  Future<SignedIn?> finishSignIn() async {
    if (!isBackFromSignIn) return null;
    final (:way, :secret, forThisAccount: _) = _started!;
    final answer = _answer;
    // An answer works only once.
    forget();
    final code = answer['code'];
    if (code == null) throw _problem(way, answer['error_code'] ?? '');
    final signedIn = await _explained(
      way,
      () => _calls.postSignedOut('/auth/v1/token?grant_type=pkce', {'auth_code': code, 'code_verifier': secret}),
    );
    _calls.startSignIn(signedIn);
    return whoSignedIn(_calls, justConnected: _isJustConnected(signedIn, way) ? way : null);
  }

  /// Our server adds Google to an account that has the same confirmed email. True when that has just happened.
  static bool _isJustConnected(Object? signedIn, SignIn way) {
    if (signedIn case {'user': {'created_at': final String made, 'identities': final List<Object?> identities}}) {
      for (final identity in identities) {
        if (identity case {'provider': final String name, 'created_at': final String added} when name == way.key) {
          final at = DateTime.parse(added);
          return at.difference(DateTime.parse(made)) > const Duration(minutes: 1) &&
              DateTime.now().difference(at) < const Duration(minutes: 5);
        }
      }
    }
    return false;
  }

  /// Null when the person isn't just back from connecting. Our server has connected it by now, so the person stays
  /// signed in as they were, and this only looks whether it worked.
  Future<({SignIn way, String? problem})?> finishConnecting() async {
    if (!_isBackFromConnecting) return null;
    final way = _started!.way;
    String? problem;
    if (_answer['code'] == null) {
      problem = _problem(way, _answer['error_code'] ?? '').message;
    } else if (await _identity(way) == null) {
      problem = _problem(way, '').message;
    }
    forget();
    return (way: way, problem: problem);
  }

  Future<void> disconnect(SignIn way) async {
    final id = (await _identity(way))?['identity_id'];
    // Removed already, on another phone for example.
    if (id == null) return;
    await _explained(way, () => _calls.delete('/auth/v1/user/identities/$id'));
  }

  Future<Map<String, Object?>?> _identity(SignIn way) async {
    final person = await _calls.get('/auth/v1/user') as Map;
    return [...?(person['identities'] as List?)?.cast<Map<String, Object?>>()]
        .where((identity) => identity['provider'] == way.key)
        .firstOrNull;
  }

  static String _unpadded(List<int> bytes) => base64Url.encode(bytes).replaceAll('=', '');

  static Future<T> _explained<T>(SignIn way, Future<T> Function() ask) async {
    try {
      return await ask();
    } on ServerSaidNo catch (no) {
      throw no.canTryLater ? no : _problem(way, no.why);
    }
  }

  static ServerProblem _problem(SignIn way, String why) => ServerProblem(switch (why) {
    'identity_already_exists' => 'That ${way.name} already opens another Sumbeam account, so it wasn’t connected.',
    'single_identity_not_deletable' => 'You made this account with ${way.name}, so it can’t be disconnected.',
    'provider_disabled' => '${way.name} isn’t switched on in Sumbeam yet. Use your email for now.',
    'manual_linking_disabled' =>
      'Sumbeam’s server doesn’t allow connecting ${way.name} to an account yet. Nothing is wrong on your side, and '
          'your email still works.',
    _ => '${way.name} didn’t finish. Nothing has changed. Try again.',
  });
}
