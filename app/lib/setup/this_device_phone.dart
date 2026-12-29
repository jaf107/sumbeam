import 'dart:io';

import 'device_kind.dart';

/// The Mac app is a computer. The iPhone and Android apps get steps of their own when they are made.
// `flutter test` also runs on a Mac, and its tests are written for the iPhone.
DeviceKind get thisDevice =>
    Platform.isMacOS && !Platform.environment.containsKey('FLUTTER_TEST') ? DeviceKind.computer : DeviceKind.iphoneIcon;
