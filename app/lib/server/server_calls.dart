import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../lock/kept_on_phone.dart';
import 'server.dart';

/// Sends requests to our server and shows it who is signed in.
///
/// A sign-in has two keys. The short one goes with every request, works for an hour and is only held in memory. The
/// long one stays on this phone and gets a new short one. It works once: each time, the server sends the next one.
class ServerCalls {
  ServerCalls({required this.address, required this.publicKey, required this._kept, http.Client? client})
    : _client = client ?? http.Client();

  static const _longKeyName = 'sign-in';

  /// A guest's own label for their data, made on this device (P3). Gone once they add an account.
  static const guestName = 'guest';

  /// Such as https://something.supabase.co
  final String address;

  /// Says which app is asking. It opens nothing without a sign-in, so it isn't a secret.
  final String publicKey;
  final KeptOnPhone _kept;
  final http.Client _client;

  String? _shortKey;
  DateTime _shortKeyEnds = DateTime(0);

  /// Shared by everyone who waits for a new short key, because the long one works only once.
  Future<void>? _renewing;

  bool get isSignedIn => _kept.read(_longKeyName) != null;

  /// Set for someone who started without an account. They may still have an anonymous sign-in, made only for Gmail.
  String? get guest => _kept.read(guestName);

  /// The small things this phone keeps, such as the data key.
  KeptOnPhone get kept => _kept;

  Future<Object?> get(String path) => _callSignedIn('GET', path);
  Future<Object?> post(String path, [Object? body]) => _callSignedIn('POST', path, body ?? const {});
  Future<Object?> put(String path, Object body) => _callSignedIn('PUT', path, body);
  Future<Object?> delete(String path) => _callSignedIn('DELETE', path);

  /// For the few requests someone makes before signing in.
  Future<Object?> getSignedOut(String path) => _call('GET', path);
  Future<Object?> postSignedOut(String path, Object body) => _call('POST', path, body);

  /// Keeps the two keys the server sent.
  void startSignIn(Object? answer) {
    if (answer case {
      'access_token': final String short,
      'refresh_token': final String long,
      'expires_in': final int seconds,
    }) {
      _shortKey = short;
      // A minute early, so it doesn't end while a request is on its way.
      _shortKeyEnds = DateTime.now().add(Duration(seconds: seconds - 60));
      _kept.write(_longKeyName, long);
    } else {
      throw ServerProblem.noInternet;
    }
  }

  void forgetSignIn() {
    _shortKey = null;
    _kept.remove(_longKeyName);
  }

  Future<Object?> _callSignedIn(String method, String path, [Object? body]) async {
    if (_shortKey == null || DateTime.now().isAfter(_shortKeyEnds)) await _renewOnce();
    final used = _shortKey;
    try {
      return await _call(method, path, body, used);
    } on ServerSaidNo catch (no) {
      if (no.status != 401) rethrow;
      // The short key was refused, which alone doesn't end the sign-in. If it was removed from another phone,
      // for example, renewing is refused too, and that does.
      if (_shortKey == used) await _renewOnce();
      return await _call(method, path, body, _shortKey);
    }
  }

  Future<void> _renewOnce() => _renewing ??= _renew().whenComplete(() => _renewing = null);

  Future<void> _renew() async {
    // Another tab of the same browser may renew at the same moment. Then its newer key is used, a few times at most.
    for (var tries = 0; tries < 3; tries++) {
      final long = _kept.read(_longKeyName);
      if (long == null) throw const SignInEnded();
      try {
        final answer = await _call('POST', '/auth/v1/token?grant_type=refresh_token', {'refresh_token': long});
        // Kept only if nothing changed: the person may have signed out while this was on its way.
        if (_kept.read(_longKeyName) == long) return startSignIn(answer);
      } on ServerSaidNo catch (no) {
        // Only a clear no ends the sign-in. A server that is busy doesn't.
        if (no.status != 400 && no.status != 401 && no.status != 403) rethrow;
        if (_kept.read(_longKeyName) == long) {
          forgetSignIn();
          throw const SignInEnded();
        }
      }
    }
    throw ServerProblem.noInternet;
  }

  Future<Object?> _call(String method, String path, [Object? body, String? shortKey]) async {
    final request = http.Request(method, Uri.parse('$address$path'))..headers['apikey'] = publicKey;
    if (shortKey != null) request.headers['authorization'] = 'Bearer $shortKey';
    if (body != null) {
      request
        ..headers['content-type'] = 'application/json'
        ..body = jsonEncode(body);
    }
    final http.Response response;
    final Object? answer;
    try {
      response = await _client.send(request).then(http.Response.fromStream).timeout(const Duration(seconds: 60));
      answer = response.bodyBytes.isEmpty ? null : jsonDecode(utf8.decode(response.bodyBytes));
    } on Exception {
      throw ServerProblem.noInternet;
    }
    if (response.statusCode < 300) return answer;
    throw ServerSaidNo(response.statusCode, switch (answer) {
      {'error_code': final String why} || {'error': final String why} || {'code': final String why} => why,
      _ => '',
    });
  }
}

/// The server answered, but refused. [why] is its short word for the reason, such as "otp_expired".
class ServerSaidNo extends ServerProblem {
  const ServerSaidNo(this.status, this.why) : super('That didn’t work. Try again in a moment.');

  final int status;
  final String why;

  /// The server is busy or being repaired.
  @override
  bool get canTryLater => status == 429 || status >= 500;

  /// For tests and error reports. The person sees [message].
  @override
  String toString() => 'The server said no: $status $why';
}

/// This phone is no longer signed in.
class SignInEnded extends ServerProblem {
  const SignInEnded() : super('You were signed out. Sign in again to open Sumbeam.');
}
