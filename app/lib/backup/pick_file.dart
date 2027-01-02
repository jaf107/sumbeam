// The web and the phone pick files in different ways. Flutter picks the right one while building.
export 'pick_file_phone.dart' if (dart.library.js_interop) 'pick_file_web.dart';
