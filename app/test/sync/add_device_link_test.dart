import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/lock/kept_on_phone.dart';
import 'package:sumbeam/lock/lock.dart';
import 'package:sumbeam/sync/add_device.dart';
import 'package:sumbeam/sync/hand_over.dart';

import '../support.dart';

void main() {
  test('a link counts only in the 10 minutes after "Add a device" was opened here', () {
    final kept = KeptWhileOpen();
    expect(isAddingDevice(kept), isFalse);
    markAddingDevice(kept);
    final now = DateTime.now();
    expect(isAddingDevice(kept, now: now), isTrue);
    expect(isAddingDevice(kept, now: now.add(const Duration(minutes: 9))), isTrue);
    expect(isAddingDevice(kept, now: now.add(const Duration(minutes: 11))), isFalse);
    expect(isAddingDevice(kept, now: now.subtract(const Duration(minutes: 1))), isFalse);
  });

  testWidgets('a link from nowhere asks nothing and sends nothing', (tester) async {
    await openApp(tester);
    final request = readAddLink(Uri.parse((await NewDevice.start()).link(Uri.base, 'phone')).fragment)!;
    final here = tester.element(find.byType(Navigator).last);
    askToAddDevice(here, request);
    await tester.pumpAndSettle();
    expect(find.textContaining('Does it show'), findsNothing);
    expect(find.text('Open “Add a device” first, then scan again'), findsWidgets);
    markAddingDevice(LockScope.of(here).kept);
    askToAddDevice(here, request);
    await tester.pumpAndSettle();
    expect(find.text('Does it show ${request.code}?'), findsOneWidget);
  });
}
