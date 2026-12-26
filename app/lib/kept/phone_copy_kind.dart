/// Keeps a person's entries on this phone, locked, so that Sumbeam opens without internet.
abstract interface class PhoneCopy {
  /// Null when there is none, or when it can't be opened any more.
  Future<String?> read(String name);

  /// False when this phone or browser lets nothing be kept.
  Future<bool> write(String name, String text);

  /// Removes everything, and the key too.
  Future<void> forget();
}

/// Forgets everything when the app closes. For tests.
class CopyWhileOpen implements PhoneCopy {
  final _kept = <String, String>{};

  @override
  Future<String?> read(String name) async => _kept[name];

  @override
  Future<bool> write(String name, String text) async {
    _kept[name] = text;
    return true;
  }

  @override
  Future<void> forget() async => _kept.clear();
}
