/// The phone apps get passkeys when they are built (Android's Credential Manager and iPhone's AuthenticationServices).
/// Until then the person picks a passcode or a recovery key.
Future<bool> passkeysCanLock() async => false;

Future<({String id, List<int> secret})?> makePasskey() async => null;

Future<List<int>?> passkeySecret(String id) async => null;
