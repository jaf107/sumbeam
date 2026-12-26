import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/look/looks.dart';
import 'package:sumbeam/shared/search_field.dart';

import 'support.dart';

Future<void> _search(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(EditableText), text);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadFonts);
  WidgetController.hitTestWarningShouldBeFatal = true;

  Future<void> openActivity(WidgetTester tester) => tap(tester, 'Activity');

  testWidgets('shows the days with their totals', (tester) async {
    await openApp(tester);
    await openActivity(tester);
    expect(find.text('৳21,700 waiting in Inbox, not counted yet'), findsOneWidget);
    expect(words('Today'), findsOneWidget);
    expect(words('৳2,080 spent'), findsOneWidget);
    expect(words('Thu, 24 Dec'), findsOneWidget);
  });

  testWidgets('searches, filters and clears', (tester) async {
    await openApp(tester);
    await openActivity(tester);
    await _search(tester, 'salary');
    expect(find.text('2 entries'), findsOneWidget);
    expect(words('+৳95,000'), findsNWidgets(2));
    expect(find.text('Income, BRAC Bank'), findsNWidgets(2));

    await tap(tester, 'Moved');
    expect(words('Nothing found'), findsOneWidget);
    await tap(tester, 'Clear search');
    expect(words('Today'), findsOneWidget);

    await tap(tester, 'Moved');
    expect(words('৳12,000 moved'), findsOneWidget);
  });

  testWidgets('See all on Home carries over what was looked at', (tester) async {
    await openApp(tester);
    await tap(tester, RegExp('^Transport'));
    await tap(tester, RegExp('^See all'));
    expect(tester.widget<SearchField>(find.byType(SearchField)).controller.text, 'Transport');

    // The tab itself starts afresh.
    await tap(tester, 'Home');
    await openActivity(tester);
    expect(tester.widget<SearchField>(find.byType(SearchField)).controller.text, '');
  });

  testWidgets('a new account is told what will come', (tester) async {
    await openApp(tester, data: empty);
    await openActivity(tester);
    expect(words('No entries yet'), findsOneWidget);
    expect(button('Add an entry'), findsNWidgets(2));
  });

  group('nothing runs out of space', () {
    for (final look in [LookName.sumbeam, LookName.bold]) {
      for (final (size, scale) in windows) {
        testWidgets('${look.name}, ${size.width.round()} wide, text $scale times as large', (tester) async {
          await openApp(tester, data: crowded, look: look, size: size, textScale: scale);
          await openActivity(tester);
          await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
          await tester.pumpAndSettle();
          await tester.drag(find.byType(CustomScrollView), const Offset(0, 2000));
          await tester.pumpAndSettle();
          await _search(tester, 'bkash');
          await _search(tester, 'nothing like this');
        });
      }
    }
  });

  testWidgets('everything tappable is large enough and has a name', (tester) async {
    await openApp(tester);
    await openActivity(tester);
    await _search(tester, 'shwapno');
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
  });
}
