// The web keeps no file, so only a phone or computer deletes one. Flutter picks the right one while building.
export 'forget_file_io.dart' if (dart.library.js_interop) 'forget_file_web.dart';
