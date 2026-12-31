import 'package:web/web.dart';

import 'device_kind.dart';

DeviceKind get thisDevice {
  final browser = window.navigator.userAgent;
  // An iPad says it is a Mac, but no Mac has a touch screen.
  final isIpad = browser.contains('Macintosh') && window.navigator.maxTouchPoints > 1;
  if (browser.contains('iPhone') || browser.contains('iPad') || isIpad) {
    final hasIcon = window.matchMedia('(display-mode: standalone)').matches;
    return hasIcon ? DeviceKind.iphoneIcon : DeviceKind.iphoneBrowser;
  }
  return browser.contains('Android') ? DeviceKind.android : DeviceKind.computer;
}

/// Our server connects Gmail for the web app on every device.
bool get mayConnectGmailHere => true;
