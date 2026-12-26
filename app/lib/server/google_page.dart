// Only the web app can leave for Google's page so far. Flutter picks the right file while building.
export 'google_page_phone.dart' if (dart.library.js_interop) 'google_page_web.dart';
