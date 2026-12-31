import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:sumbeam/lock/face_unlock.dart';
import 'package:sumbeam/server/outside_page.dart';
import 'package:sumbeam/setup/device_kind.dart';
import 'package:sumbeam/setup/this_device.dart';

/// Checks on an Android phone or emulator what only Android does, with invented values. `app/README.md` says how.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  test('the Android app gets the Android setup', () {
    expect(thisDevice, DeviceKind.android);
  });

  test('the locked store keeps a value and forgets it', () async {
    // The same store as lock/kept_here_phone.dart; the key name is its own, so a real sign-in is never touched.
    const store = FlutterSecureStorage(aOptions: AndroidOptions(resetOnError: false));
    await store.write(key: 'invented-test', value: 'invented value');
    expect(await store.read(key: 'invented-test'), 'invented value');
    await store.delete(key: 'invented-test');
    expect(await store.read(key: 'invented-test'), isNull);
  });

  test('with no finger remembered, the fingers count as changed', () async {
    // FaceSet.kt: no key yet reads as "changed", so fingerprint unlock stays off.
    expect(await const DeviceFaceUnlock().sameFaces(), isFalse);
  });

  // Needs a helper outside the app: once the browser shows, run
  // `adb shell am start -a android.intent.action.VIEW -d "app.sumbeam://signed-in?code=invented&state=made-up"`.
  test('the browser sends the person back to the open app', () async {
    final back = await openSignInPage!(Uri.parse('https://example.com/'));
    expect(back, {'code': 'invented', 'state': 'made-up'});
  }, skip: const bool.fromEnvironment('WITH_BROWSER') ? false : 'needs WITH_BROWSER and the adb line above');
}
