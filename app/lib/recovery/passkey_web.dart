import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:web/web.dart';

/// A passkey proves who you are without a password. Its PRF extension also gives a secret: the same 32 bytes each
/// time the same passkey is asked with the same [_ask], and nothing that anyone without the passkey can work out.
/// Apple and Google keep the passkey, so it reaches the person's new phone with their account.
final _ask = Uint8List.fromList(utf8.encode('sumbeam data key'));

/// Whether this browser can lock data with a passkey. A browser that can't tell is given a try, and
/// [makePasskey] then says if it worked.
Future<bool> passkeysCanLock() async {
  try {
    if (!globalContext.has('PublicKeyCredential')) return false;
    final passkeys = globalContext['PublicKeyCredential']! as JSObject;
    if (passkeys.has('getClientCapabilities')) {
      final can = await passkeys.callMethod<JSPromise<JSObject>>('getClientCapabilities'.toJS).toDart;
      final prf = can['extension:prf'];
      if (prf != null) return prf.dartify() == true;
    }
    final face = passkeys.callMethod<JSPromise<JSBoolean>>('isUserVerifyingPlatformAuthenticatorAvailable'.toJS);
    return (await face.toDart).toDart;
  } catch (_) {
    return false;
  }
}

/// Makes a passkey, and returns its id and its secret. Null when the person stopped, or when the passkey keeper
/// (some password managers, for one) gives no secret.
Future<({String id, List<int> secret})?> makePasskey() async {
  try {
    final made = await _credentials('create', {
      'rp': _object({'name': 'Sumbeam'.toJS}),
      'user': _object({'id': _random(16), 'name': 'Sumbeam'.toJS, 'displayName': 'Sumbeam'.toJS}),
      'pubKeyCredParams': [
        for (final kind in [-7, -257]) _object({'type': 'public-key'.toJS, 'alg': kind.toJS}),
      ].toJS,
      'authenticatorSelection': _object({'residentKey': 'required'.toJS, 'userVerification': 'required'.toJS}),
    });
    if (made == null) return null;
    final id = base64UrlEncode((made['rawId']! as JSArrayBuffer).toDart.asUint8List());
    // Some keepers give the secret while making the passkey. The others give it only when it is used, so the person
    // is asked for their face or finger a second time.
    final secret = _secretIn(made) ?? await passkeySecret(id);
    return secret == null ? null : (id: id, secret: secret);
  } catch (_) {
    return null;
  }
}

/// The secret of the passkey [id], after the person shows their face or finger. Null when they stopped.
Future<List<int>?> passkeySecret(String id) async {
  try {
    final used = await _credentials('get', {
      'allowCredentials': [
        _object({'type': 'public-key'.toJS, 'id': Uint8List.fromList(base64Url.decode(id)).toJS}),
      ].toJS,
      'userVerification': 'required'.toJS,
    });
    return used == null ? null : _secretIn(used);
  } catch (_) {
    return null;
  }
}

/// Our server checks nothing here: the secret is the point, not the sign-in. So the challenge is only random.
Future<JSObject?> _credentials(String call, Map<String, JSAny?> options) {
  final asked = _object({
    ...options,
    'challenge': _random(32),
    'extensions': _object({
      'prf': _object({
        'eval': _object({'first': _ask.toJS}),
      }),
    }),
  });
  final credentials = window.navigator.credentials as JSObject;
  return credentials.callMethod<JSPromise<JSObject?>>(call.toJS, _object({'publicKey': asked})).toDart;
}

List<int>? _secretIn(JSObject credential) {
  final results = credential.callMethod<JSObject>('getClientExtensionResults'.toJS);
  final first = ((results['prf'] as JSObject?)?['results'] as JSObject?)?['first'];
  if (first == null) return null;
  return first.isA<JSArrayBuffer>()
      ? (first as JSArrayBuffer).toDart.asUint8List()
      : (first as JSUint8Array).toDart; // the standard allows either
}

JSObject _object(Map<String, JSAny?> fields) {
  final made = JSObject();
  fields.forEach((name, value) => made.setProperty(name.toJS, value));
  return made;
}

JSUint8Array _random(int length) => Uint8List.fromList(SecretKeyData.random(length: length).bytes).toJS;
