/// A few small things this phone or browser remembers after Sumbeam closes. Never money.
abstract interface class KeptOnPhone {
  String? read(String name);
  void write(String name, String value);
  void remove(String name);

  /// Done once every write and removal so far is really stored. A key must be stored before anything is locked with it.
  Future<void> saved();
}

/// Forgets everything when the app closes. For tests, and until the real server is connected.
class KeptWhileOpen implements KeptOnPhone {
  final _kept = <String, String>{};

  @override
  String? read(String name) => _kept[name];

  @override
  void write(String name, String value) => _kept[name] = value;

  @override
  void remove(String name) => _kept.remove(name);

  @override
  Future<void> saved() async {}
}
