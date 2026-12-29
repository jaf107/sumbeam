import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/inbox/question_page.dart';
import 'package:sumbeam/made_up/december.dart';
import 'package:sumbeam/setup/device_kind.dart';
import 'package:sumbeam/shared/side_menu.dart';
import 'package:sumbeam/shared/tap_area.dart';

import 'support.dart';

final _questions = [for (final question in december.openQuestions) question.id];

Future<void> _openInbox(WidgetTester tester, {DeviceKind device = DeviceKind.computer}) async {
  await openApp(tester, data: december, size: const Size(1440, 900), device: device);
  final inbox = find.byWidgetPredicate((widget) => widget is TapArea && widget.label.startsWith('Inbox'));
  await tester.tap(find.descendant(of: find.byType(SideMenu), matching: inbox));
  await tester.pumpAndSettle();
}

String _open(WidgetTester tester) => tester.widget<QuestionPage>(find.byType(QuestionPage)).id;

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key, {LogicalKeyboardKey? holding}) async {
  if (holding != null) await tester.sendKeyDownEvent(holding);
  await tester.sendKeyEvent(key);
  if (holding != null) await tester.sendKeyUpEvent(holding);
  await tester.pumpAndSettle();
}

Future<void> _pressQuestionMark(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyDownEvent(LogicalKeyboardKey.slash, character: '?');
  await tester.sendKeyUpEvent(LogicalKeyboardKey.slash);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadFonts);
  WidgetController.hitTestWarningShouldBeFatal = true;

  testWidgets('a digit gives the answer in that place, and the next question comes', (tester) async {
    await _openInbox(tester);
    expect(_open(tester), _questions[0]);
    expect(words('1'), findsWidgets, reason: 'each tile shows its key');
    await _press(tester, LogicalKeyboardKey.digit1);
    expect(_open(tester), _questions[1]);
    expect(words('Last answer:'), findsOneWidget);
    await _press(tester, LogicalKeyboardKey.numpad1);
    expect(_open(tester), _questions[2], reason: 'the number keys at the side work too');
  });

  testWidgets('the arrows go from question to question, and L leaves one for later', (tester) async {
    await _openInbox(tester);
    await _press(tester, LogicalKeyboardKey.arrowDown);
    expect(_open(tester), _questions[1]);
    await _press(tester, LogicalKeyboardKey.arrowUp);
    expect(_open(tester), _questions[0]);
    await _press(tester, LogicalKeyboardKey.arrowUp);
    expect(_open(tester), _questions[0], reason: 'nothing comes before the first');
    await _press(tester, LogicalKeyboardKey.keyL);
    expect(_open(tester), _questions[1]);
    expect(words('Last answer:'), findsNothing, reason: 'Later gives no answer');
  });

  for (final (name, holding) in [('⌘Z', LogicalKeyboardKey.metaLeft), ('Ctrl+Z', LogicalKeyboardKey.controlLeft)]) {
    testWidgets('$name takes the last answer back', (tester) async {
      await _openInbox(tester);
      await _press(tester, LogicalKeyboardKey.digit1);
      expect(_open(tester), _questions[1]);
      await _press(tester, LogicalKeyboardKey.keyZ, holding: holding);
      expect(_open(tester), _questions[0]);
      expect(words('Last answer:'), findsNothing);
    });
  }

  testWidgets('? and the Keys button show the keys, and Escape closes them', (tester) async {
    await _openInbox(tester);
    await _pressQuestionMark(tester);
    expect(find.text('Keys in the Inbox'), findsOneWidget);
    await _press(tester, LogicalKeyboardKey.digit1);
    expect(_open(tester), _questions[0], reason: 'no answer while the keys are shown');
    await _press(tester, LogicalKeyboardKey.escape);
    expect(find.text('Keys in the Inbox'), findsNothing);
    await tap(tester, 'Keys');
    expect(find.text('Keys in the Inbox'), findsOneWidget);
    await _press(tester, LogicalKeyboardKey.escape);
    await _press(tester, LogicalKeyboardKey.digit1);
    expect(_open(tester), _questions[1], reason: 'the keys work again once the window is closed');
  });

  testWidgets('a tablet without a keyboard of its own has no keys and no digits', (tester) async {
    await _openInbox(tester, device: DeviceKind.android);
    expect(_open(tester), _questions[0]);
    expect(button('Keys'), findsNothing);
    await _press(tester, LogicalKeyboardKey.digit1);
    await _press(tester, LogicalKeyboardKey.arrowDown);
    expect(_open(tester), _questions[0]);
    expect(words('Last answer:'), findsNothing);
  });

  testWidgets('the keys still work after a question in the list was clicked', (tester) async {
    await _openInbox(tester);
    await tap(tester, 'Food, Spent');
    expect(_open(tester), _questions[1]);
    await _press(tester, LogicalKeyboardKey.keyL);
    expect(_open(tester), _questions[2]);
  });
}
