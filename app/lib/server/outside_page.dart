// The web app leaves for Google's page. The iPhone app opens it in a sign-in window. Flutter picks the right file while building.
export 'outside_page_phone.dart' if (dart.library.js_interop) 'outside_page_web.dart';
