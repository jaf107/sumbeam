// Only browsers can make a passkey that locks data for now. Flutter picks the right one while building.
export 'passkey_phone.dart' if (dart.library.js_interop) 'passkey_web.dart';
