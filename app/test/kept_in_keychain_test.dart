import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/lock/kept_here.dart';
import 'package:sumbeam/recovery/locked_key.dart';

void main() {
  test('the sign-in is still there after Sumbeam closes and opens again', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final first = await keptHere();
    first.write('way', 'email');
    first.write('yes', 'true');
    first.remove('yes');

    final again = await keptHere();
    expect(again.read('way'), 'email');
    expect(again.read('yes'), isNull);
  });

  test('a Keychain that can’t be read is never taken as empty, so no new data key replaces the real one', () async {
    final keychain = _ShutKeychain({dataKeyName: 'the real key'});
    FlutterSecureStoragePlatform.instance = keychain;

    await expectLater(keptHere(), throwsA(isA<StateError>()));
    expect(keychain.data, {dataKeyName: 'the real key'});
  });
}

/// Like the iPhone's Keychain before the first unlock after a restart.
class _ShutKeychain extends TestFlutterSecureStoragePlatform {
  _ShutKeychain(super.data);

  @override
  Future<Map<String, String>> readAll({required Map<String, String> options}) => throw StateError('locked');
}
