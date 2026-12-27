/// Where Sumbeam is open. It decides which steps the setup has.
enum DeviceKind {
  /// In Safari, Chrome or another browser, not opened from an icon yet.
  iphoneBrowser,

  /// Opened from its icon on the Home Screen.
  iphoneIcon,
  android,
  computer;

  bool get isIphone => this == iphoneBrowser || this == iphoneIcon;
}
