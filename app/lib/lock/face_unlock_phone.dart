import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_darwin/local_auth_darwin.dart';

import 'face_unlock.dart';

/// Face ID or Touch ID on an iPhone and a Mac, and a fingerprint on Android.
class DeviceFaceUnlock implements FaceUnlock {
  const DeviceFaceUnlock();

  static final _auth = LocalAuthentication();

  /// Apple drops a `biometryCurrentSet` item when a face or finger is added or removed. Kept apart from the other
  /// Keychain items (`kept_here_phone.dart`), so reading those never asks for a face.
  static const _secret = 'face-set';
  static const _options = [AccessControlFlag.biometryCurrentSet];
  static const _store = FlutterSecureStorage(
    iOptions: IOSOptions(
      accountName: 'sumbeam_face',
      accessibility: KeychainAccessibility.unlocked_this_device,
      accessControlFlags: _options,
      // kSecUseAuthenticationUIFail: answer at once instead of asking for a face.
      authenticationUIBehavior: 'u_AuthUIF',
    ),
    mOptions: MacOsOptions(
      accountName: 'sumbeam_face',
      accessibility: KeychainAccessibility.unlocked_this_device,
      accessControlFlags: _options,
      authenticationUIBehavior: 'u_AuthUIF',
    ),
  );

  /// The Keychain's errSecInteractionNotAllowed: the secret is there, and only a current face could read it.
  static const _isThere = -25308;

  @override
  Future<String?> name() async {
    try {
      final kinds = await _auth.getAvailableBiometrics();
      if (kinds.isEmpty || !await _auth.canCheckBiometrics) return null;
      if (Platform.isAndroid) return 'fingerprint';
      return kinds.contains(BiometricType.face) ? 'Face ID' : 'Touch ID';
    } on Object {
      // Tests, and devices the package doesn't know.
      return null;
    }
  }

  @override
  Future<FaceAnswer> ask(String reason) async {
    try {
      final isYes = await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: true,
        // An empty title hides the "Enter Password" button of the iPhone and the Mac. Our own passcode is on the page.
        authMessages: const [
          IOSAuthMessages(localizedFallbackTitle: ''),
          MacOSAuthMessages(localizedFallbackTitle: ''),
        ],
      );
      return isYes ? FaceAnswer.yes : FaceAnswer.no;
    } on LocalAuthException catch (problem) {
      return switch (problem.code) {
        LocalAuthExceptionCode.temporaryLockout || LocalAuthExceptionCode.biometricLockout => FaceAnswer.lockedOut,
        _ => FaceAnswer.no,
      };
    } on Object {
      return FaceAnswer.no;
    }
  }

  /// Android keeps a key that a new or removed finger drops (`FaceSet.kt`).
  static const _android = MethodChannel('app.sumbeam/face-set');

  @override
  Future<bool> remember() async {
    if (Platform.isAndroid) return await _android.invokeMethod<bool>('remember') ?? false;
    try {
      // A fresh item each time, since changing one that is there would ask for a face.
      await _store.delete(key: _secret);
      await _store.write(key: _secret, value: 'on');
      return true;
    } on Object {
      return false;
    }
  }

  @override
  Future<bool> sameFaces() async {
    if (Platform.isAndroid) return await _android.invokeMethod<bool>('same') ?? false;
    try {
      // A dropped item reads as nothing. Reading one that is there would need a face, so the Keychain says no.
      await _store.read(key: _secret);
      return false;
    } on PlatformException catch (problem) {
      return problem.details == _isThere;
    } on Object {
      return false;
    }
  }
}
