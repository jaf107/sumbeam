import 'dart:io';

import 'package:local_auth/local_auth.dart';
import 'package:local_auth_darwin/local_auth_darwin.dart';

import 'face_unlock.dart';

/// Face ID or Touch ID on an iPhone and a Mac, and a fingerprint on Android.
class DeviceFaceUnlock implements FaceUnlock {
  const DeviceFaceUnlock();

  static final _auth = LocalAuthentication();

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
}
