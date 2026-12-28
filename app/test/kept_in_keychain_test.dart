import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/lock/kept_here.dart';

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
}
