import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/made_up/made_up_server.dart';
import 'package:sumbeam/shared/open_page.dart';
import 'package:sumbeam/sync/new_device_page.dart';

import '../support.dart';

void main() {
  testWidgets('the right recovery key opens the data on a new device, and a wrong one says so', (tester) async {
    await openApp(tester);
    var added = 0;
    openFullPage(
      tester.element(find.byType(Navigator).first),
      NewDevicePage(onBack: () {}, onAdded: () => added++, rounds: 10),
    );
    await tester.pumpAndSettle();
    expect(find.text('QR code'), findsNothing);
    expect(find.bySemanticsLabel('QR code'), findsOneWidget);
    await tap(tester, 'No other device? Use your recovery key');
    await tester.enterText(find.byType(EditableText).first, MadeUpServer.paperKey.replaceAll('K', 'X'));
    await tap(tester, 'Open my data');
    expect(find.text('That key doesn’t open your data.'), findsOneWidget);
    expect(added, 0);
    await tester.enterText(find.byType(EditableText).first, MadeUpServer.paperKey.toLowerCase());
    await tap(tester, 'Open my data');
    expect(added, 1);
  });
}
