// Only the web app can leave for a page of Google's so far. Flutter picks the right file while building.
export 'outside_page_phone.dart' if (dart.library.js_interop) 'outside_page_web.dart';
