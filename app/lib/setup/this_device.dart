// The web and the phone find this out in different ways. Flutter picks the right one while building.
export 'this_device_phone.dart' if (dart.library.js_interop) 'this_device_web.dart';
