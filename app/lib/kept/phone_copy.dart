// The web and the phone keep things in different places. Flutter picks the right one while building.
export 'phone_copy_phone.dart' if (dart.library.js_interop) 'phone_copy_web.dart';
