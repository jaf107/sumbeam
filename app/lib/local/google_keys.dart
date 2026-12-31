import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../server/server.dart';
import '../server/server_calls.dart';
import 'gmail_reader.dart';

/// Google's id for Sumbeam's iPhone and Mac apps (an "iOS" client, which serves both). It is not a secret.
const _appleClient = String.fromEnvironment('GOOGLE_CLIENT');

/// How this build gets Gmail keys. Null on the web, which asks our server (P20).
GoogleKeys? googleKeysHere() => kIsWeb
    ? null
    : GoogleKeys(const {TargetPlatform.iOS, TargetPlatform.macOS}.contains(defaultTargetPlatform) ? _appleClient : '');

/// Gets and renews the Gmail key straight from Google, with PKCE and no client secret, so our server never sees it.
class GoogleKeys {
  GoogleKeys(this.client, [http.Client? http]) : _http = http;

  /// Empty in a build without one, or on a device Google has no client for yet (Android).
  final String client;
  final http.Client? _http;

  static const scope = 'https://www.googleapis.com/auth/gmail.readonly';

  /// Google sends its answer to the client's own id, reversed. Apple's sign-in window catches it.
  String get _back => '${client.split('.').reversed.join('.')}:/oauth2redirect';

  /// Google's page, and the two secrets that must come back to [finish].
  Future<({Uri url, String verifier, String state})> start() async {
    if (client.isEmpty) throw const ServerProblem('Gmail isn’t set up in this build.');
    final verifier = _random(), state = _random();
    final challenge = _unpadded((await Sha256().hash(ascii.encode(verifier))).bytes);
    final url = Uri.https('accounts.google.com', '/o/oauth2/v2/auth', {
      'client_id': client,
      'redirect_uri': _back,
      'response_type': 'code',
      'scope': scope,
      'code_challenge': challenge,
      'code_challenge_method': 'S256',
      'state': state,
      'prompt': 'consent',
    });
    return (url: url, verifier: verifier, state: state);
  }

  /// Swaps Google's one-time code for the long key, and reads which Gmail it opens.
  Future<({String email, String refreshToken, String access, DateTime ends})> finish(
    String code,
    String verifier,
  ) async {
    final got = await _token({
      'grant_type': 'authorization_code',
      'code': code,
      'code_verifier': verifier,
      'redirect_uri': _back,
    });
    final refresh = got['refresh_token'];
    // The box for reading emails wasn't ticked.
    if (refresh is! String || !'${got['scope']}'.split(' ').contains(scope)) {
      throw const ServerSaidNo(400, 'permission_missing');
    }
    final access = got['access_token']! as String;
    final profile = await _send(
      (h) => h.get(
        Uri.https('gmail.googleapis.com', '/gmail/v1/users/me/profile'),
        headers: {'authorization': 'Bearer $access'},
      ),
    );
    final email = profile.statusCode == 200 ? (jsonDecode(profile.body) as Map)['emailAddress'] : null;
    if (email is! String) throw ServerProblem.noInternet;
    return (email: email, refreshToken: refresh, access: access, ends: _ends(got));
  }

  /// A key that opens Gmail for about an hour.
  Future<({String access, DateTime ends})> renew(String refreshToken) async {
    final got = await _token({'grant_type': 'refresh_token', 'refresh_token': refreshToken});
    return (access: got['access_token']! as String, ends: _ends(got));
  }

  Future<Map<String, Object?>> _token(Map<String, String> asked) async {
    final res = await _send(
      (h) => h.post(Uri.https('oauth2.googleapis.com', '/token'), body: {'client_id': client, ...asked}),
    );
    final Object? body;
    try {
      body = jsonDecode(res.body);
    } on FormatException {
      throw ServerProblem.noInternet;
    }
    if (body case {'error': 'invalid_grant'}) throw GmailReconnect();
    if (res.statusCode != 200 || body is! Map<String, Object?> || body['access_token'] is! String) {
      throw ServerProblem.noInternet;
    }
    return body;
  }

  Future<http.Response> _send(Future<http.Response> Function(http.Client) ask) async {
    final h = _http ?? http.Client();
    try {
      return await ask(h).timeout(const Duration(seconds: 20));
    } on Exception catch (e) {
      if (e is ServerProblem || e is GmailReconnect) rethrow;
      throw ServerProblem.noInternet;
    } finally {
      if (_http == null) h.close();
    }
  }

  static DateTime _ends(Map<String, Object?> got) =>
      DateTime.now().add(Duration(seconds: (got['expires_in'] as num?)?.toInt() ?? 3600));

  static String _random() => _unpadded(List.generate(32, (_) => Random.secure().nextInt(256)));
  static String _unpadded(List<int> bytes) => base64Url.encode(bytes).replaceAll('=', '');
}
