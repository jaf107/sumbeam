import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/shared/open_page.dart';
import 'package:sumbeam/sync/hand_over.dart';
import 'package:sumbeam/sync/scan_page.dart';

import '../support.dart';

/// A new device's link, invented: an id and a public key of 32 zero bytes.
final _link = 'https://sumbeam.app/#add=00000000-0000-4000-8000-000000000000.${'A' * 43}=.computer';

void main() {
  testWidgets('a QR code of something else says so, and a Sumbeam one is read once', (tester) async {
    await openApp(tester);
    final camera = FakeCamera();
    final read = <AddRequest>[];
    openFullPage(
      tester.element(find.byType(Navigator).first),
      ScanPage(onBack: () {}, onRead: read.add, camera: camera.call),
    );
    await tester.pumpAndSettle();
    expect(
      find.ancestor(of: find.byType(EmptyCamera), matching: find.bySemanticsLabel('Scan the QR code')),
      findsOneWidget,
    );

    camera.seen('https://example.com/#add=nothing');
    await tester.pump();
    expect(find.text('Not a Sumbeam QR code'), findsOneWidget);
    expect(read, isEmpty);

    camera.seen(_link);
    camera.seen(_link);
    expect(read.single.kind, 'computer');
    expect(read.single.code, compareCode(_link.split('#add=').last));
  });

  testWidgets('a refused camera offers Settings, and goes when the camera works', (tester) async {
    await openApp(tester);
    final camera = FakeCamera();
    await openScanPage(tester, camera);
    camera.problem(CameraProblem.refused);
    await tester.pumpAndSettle();
    expect(find.text('Allow the camera in Settings'), findsOneWidget);
    expect(button('Open Settings'), findsOneWidget);
    camera.problem(null);
    await tester.pumpAndSettle();
    expect(find.text('Allow the camera in Settings'), findsNothing);
    expect(find.text('Open Settings').hitTestable(), findsNothing);
  });

  testWidgets('the scan closes by itself after 10 minutes', (tester) async {
    await openApp(tester);
    var closed = 0;
    openFullPage(
      tester.element(find.byType(Navigator).first),
      ScanPage(onBack: () => closed++, onRead: (_) {}, camera: FakeCamera().call),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(minutes: 9, seconds: 59));
    expect(closed, 0);
    await tester.pump(const Duration(seconds: 1));
    expect(closed, 1);
    await tester.pump();
    expect(find.text('The scan stopped after 10 minutes'), findsOneWidget);
  });
}
