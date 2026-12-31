import 'dart:io';

import 'device_kind.dart';

/// The Mac app is a computer.
// `flutter test` also runs on a Mac, and its tests are written for the iPhone.
DeviceKind get thisDevice => switch (Platform.operatingSystem) {
  'android' => DeviceKind.android,
  'macos' when !Platform.environment.containsKey('FLUTTER_TEST') => DeviceKind.computer,
  _ => DeviceKind.iphoneIcon,
};

/// The Android app has no Google client of its own for Gmail yet (`docs/status.md`).
bool get mayConnectGmailHere => !Platform.isAndroid;
