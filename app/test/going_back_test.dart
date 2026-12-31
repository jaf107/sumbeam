import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/shared/bottom_bar.dart';

import 'support.dart';

final _bar = find.byType(BottomBar);
final _iPhone = TargetPlatformVariant.only(TargetPlatform.iOS);

Future<void> _swipe(WidgetTester tester, {double from = 195, double by = 300}) async {
  await tester.dragFrom(Offset(from, 420), Offset(by, 0));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadFonts);
  WidgetController.hitTestWarningShouldBeFatal = true;

  testWidgets('Settings, the Inbox and Months are not tabs, so the bottom bar fades out on them', (tester) async {
    await openApp(tester);
    for (final open in ['Settings and your account', RegExp('^Inbox'), 'Look back at other months']) {
      if (open == 'Look back at other months') await tap(tester, 'Activity');
      await tap(tester, open);
      expect(_bar.hitTestable(), findsNothing, reason: '$open');
      expect(find.bySemanticsLabel('Home'), findsNothing, reason: 'a screen reader skips it too');
      await tap(tester, 'Back');
      expect(_bar.hitTestable(), findsOneWidget, reason: 'back from $open');
    }
  });

  testWidgets('a page opened from Settings keeps the bar away', (tester) async {
    await openApp(tester);
    await tap(tester, 'Settings and your account');
    await tap(tester, RegExp('^Appearance'));
    expect(_bar.hitTestable(), findsNothing);
  });

  testWidgets('a page opened from a tab keeps the bar', (tester) async {
    await openApp(tester);
    await tester.tap(button('Accounts').hitTestable().last);
    await tester.pumpAndSettle();
    await tap(tester, RegExp('^Cash,'));
    expect(_bar.hitTestable(), findsOneWidget);
  });

  testWidgets('an iPhone goes back with a swipe from anywhere on the page, and from its edge', (tester) async {
    await openApp(tester);
    for (final from in [195.0, 5.0]) {
      await tap(tester, 'Settings and your account');
      await tap(tester, RegExp('^Appearance'));
      await _swipe(tester, from: from);
      expect(button(RegExp('^Appearance')), findsOneWidget, reason: 'back on Settings, from $from');
      await _swipe(tester, from: from);
      expect(button('Settings and your account'), findsOneWidget, reason: 'back on Home, from $from');
      expect(_bar.hitTestable(), findsOneWidget);
    }
  }, variant: _iPhone);

  testWidgets('a short swipe on an iPhone leaves the page where it is', (tester) async {
    await openApp(tester);
    await tap(tester, 'Settings and your account');
    await _swipe(tester, by: 60);
    expect(button(RegExp('^Appearance')), findsOneWidget);
    expect(_bar.hitTestable(), findsNothing);
  }, variant: _iPhone);

  testWidgets('a swipe never closes a page for typing or the first page of a tab', (tester) async {
    await openApp(tester);
    await _swipe(tester);
    expect(button('Settings and your account'), findsOneWidget);
    await tap(tester, 'Add an entry');
    await _swipe(tester);
    expect(button('5'), findsOneWidget, reason: 'the number keys are still there');
  }, variant: _iPhone);

  testWidgets('a swipe on an Inbox card answers it and stays on the question', (tester) async {
    await openApp(tester);
    await tap(tester, RegExp('^Inbox'));
    await tap(tester, RegExp('^Paid twice'));
    await tester.dragFrom(const Offset(195, 330), const Offset(250, 0));
    await tester.pumpAndSettle();
    expect(words('Kept as two entries'), findsOneWidget);
  }, variant: _iPhone);
}
