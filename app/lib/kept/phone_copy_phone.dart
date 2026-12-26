import 'phone_copy_kind.dart';

/// The iPhone app gets a locked file of its own when it is made. Until then nothing is kept.
PhoneCopy phoneCopy() => _NoCopy();

class _NoCopy implements PhoneCopy {
  @override
  Future<String?> read(String name) async => null;

  @override
  Future<bool> write(String name, String text) async => false;

  @override
  Future<void> forget() async {}
}
