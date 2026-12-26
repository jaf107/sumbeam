import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/entries/add_entry.dart';
import 'package:sumbeam/setup/device_kind.dart';
import 'package:sumbeam/shared/big_button.dart';
import 'package:sumbeam/shared/number_keys.dart';
import 'package:sumbeam/shared/text_box.dart';

import 'support.dart';

const _computer = Size(1440, 900);

void main() {
  setUpAll(loadFonts);

  testWidgets('in a wide window, the button is just under the text', (tester) async {
    await openSetup(tester, device: DeviceKind.computer, size: _computer);
    await tap(tester, 'Get started');
    final text = tester.getRect(
      words('This keeps your entries safe if you lose your phone. It doesn’t open your email. You choose that next.'),
    );
    expect(tester.getRect(find.byType(BigButton).first).top - text.bottom, inInclusiveRange(8, 60));
    expect(tester.getRect(find.byType(BigButton).last).bottom, lessThan(_computer.height * .75));
  });

  testWidgets('on a phone, the button stays at the bottom', (tester) async {
    await openSetup(tester);
    await tap(tester, 'Get started');
    await tap(tester, 'Sign up with email');
    // 34 for the phone's own line at the bottom, and 16 of ours.
    expect(tester.getRect(find.byType(BigButton)).bottom, 844 - 34 - 16);
  });

  testWidgets('typed words stay when the window becomes narrow', (tester) async {
    await openSetup(tester, device: DeviceKind.computer, size: _computer);
    await tap(tester, 'Get started');
    await tap(tester, 'Sign up with email');
    await tester.enterText(find.byType(EditableText), 'new@example.com');
    tester.view.physicalSize = const Size(390, 844) * 2;
    await tester.pumpAndSettle();
    expect(find.text('new@example.com'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('adding an entry in a wide window keeps Save near the keys', (tester) async {
    await openApp(tester, size: _computer);
    await tap(tester, RegExp('^Add'));
    expect(find.byType(AddEntry), findsOneWidget);
    expect(tester.getRect(find.byType(BigButton)).bottom, lessThan(_computer.height - 40));
    final lastField = tester.getRect(find.byType(TextBox)).bottom;
    expect(tester.getRect(find.byType(NumberPad)).top - lastField, greaterThanOrEqualTo(12));
  });
}
