// The web has no Face ID. Flutter picks the right file while building.
export 'face_unlock_phone.dart' if (dart.library.js_interop) 'face_unlock_web.dart';

/// What Face ID, Touch ID or a fingerprint answered.
enum FaceAnswer { yes, no, lockedOut, changed }

/// The device's own check of a face or finger. Never the phone's own PIN, which others may know.
abstract interface class FaceUnlock {
  /// "Face ID", "Touch ID" or "fingerprint". Null where there is none, as in the web app.
  Future<String?> name();

  Future<FaceAnswer> ask(String reason);

  /// Keeps a small secret that only the faces or fingers enrolled now can read. False when it couldn't.
  Future<bool> remember();

  /// False when a face or finger was added or removed since [remember], or the secret is gone. Never asks for a face.
  Future<bool> sameFaces();
}
