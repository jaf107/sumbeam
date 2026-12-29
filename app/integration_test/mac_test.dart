import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:sumbeam/setup/device_kind.dart';
import 'package:sumbeam/setup/this_device.dart';

/// Checks on a Mac that the app is laid out for a computer, and that the Keychain keeps a value, as the sign-in and
/// the data key need. `app/README.md` says how.
/// It uses an account of its own, so the real sign-in and data key are never touched.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  test('the Mac app gets the computer\'s setup and the menu on the left', () {
    expect(thisDevice, DeviceKind.computer);
  });

  test('the Mac Keychain keeps a value and forgets it', () async {
    // The same Keychain as lock/kept_here_phone.dart, under another account name.
    const store = FlutterSecureStorage(
      mOptions: MacOsOptions(
        accessibility: KeychainAccessibility.first_unlock_this_device,
        accountName: 'sumbeam-mac-test',
      ),
    );
    await store.write(key: 'invented', value: 'invented value');
    expect(await store.readAll(), {'invented': 'invented value'});
    await store.delete(key: 'invented');
    expect(await store.readAll(), isEmpty);
  });
}
