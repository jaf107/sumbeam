import 'face_unlock.dart';

/// A browser can't check a face for us.
class DeviceFaceUnlock implements FaceUnlock {
  const DeviceFaceUnlock();

  @override
  Future<String?> name() async => null;

  @override
  Future<FaceAnswer> ask(String reason) async => FaceAnswer.no;

  @override
  Future<bool> remember() async => false;

  @override
  Future<bool> sameFaces() async => false;
}
