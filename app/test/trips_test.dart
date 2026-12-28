import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/inbox/todo_card.dart';
import 'package:sumbeam/money/days.dart';
import 'package:sumbeam/money/trips.dart';

import 'support.dart';

Future<void> _openTrip(WidgetTester tester) async {
  await openApp(tester, data: withTrip);
  await tap(tester, 'Activity');
  await tap(tester, 'Label a trip');
}

void main() {
  setUpAll(loadFonts);
  WidgetController.hitTestWarningShouldBeFatal = true;

  test('payments in one currency close together are a trip, and a monthly one is not part of it', () {
    final trip = withTrip.trips.firstWhere((t) => t.currency == 'SAR');
    expect([for (final e in trip.payments) e.id], ['trip 1', 'trip 2', 'trip 3', 'trip 4']);
    expect(trip.dates, '${day(2026, 10, 17).shortName} to ${day(2026, 11, 1).shortName}');
    expect(currencyName('SAR'), 'Saudi riyal');
    expect(currencyName('XYZ'), 'XYZ');
    expect(withTrip.tripToAsk?.key, 'SAR:2026-10-17');
  });

  testWidgets('a trip is labelled, with the monthly payment left unticked', (tester) async {
    await _openTrip(tester);
    expect(button(RegExp('^Paid in, Saudi riyal')), findsOneWidget);
    expect(button(RegExp('^Sample Music, .*every month')), findsOneWidget);
    expect(button('Label 4 payments'), findsOneWidget);
    await tap(tester, RegExp('^Sample Taxi'));
    expect(button('Label 3 payments'), findsOneWidget, reason: 'one was unticked');
    await tap(tester, RegExp('^Label, Choose'));
    await tester.enterText(find.byType(EditableText).last, 'Sample trip');
    await tester.pumpAndSettle();
    await tap(tester, 'Add');
    expect(button(RegExp('^Label, Sample trip')), findsOneWidget);
    await tap(tester, 'Label 3 payments');
    expect(find.text('Sample trip on 3 payments'), findsOneWidget);
  });

  testWidgets('the Inbox asks about a trip, and "No" is remembered', (tester) async {
    await openApp(tester, data: withTrip);
    await tap(tester, RegExp('^Inbox'));
    await tester.scrollUntilVisible(words('Were you on a trip?'), 200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    final card = find.ancestor(of: words('Were you on a trip?'), matching: find.byType(TodoCard));
    await tester.tap(find.descendant(of: card, matching: button('No')));
    await tester.pumpAndSettle();
    expect(find.text('Sumbeam won’t ask again'), findsOneWidget);
    expect(words('Were you on a trip?'), findsNothing);
  });

  testWidgets('"Label them" opens the trip, filled in, and a labelled trip isn\'t asked about', (tester) async {
    await openApp(tester, data: withTrip);
    await tap(tester, RegExp('^Inbox'));
    await tester.scrollUntilVisible(words('Were you on a trip?'), 200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tap(tester, 'Label them');
    expect(button(RegExp('^Paid in, Saudi riyal')), findsOneWidget);
    expect(button('Label 4 payments'), findsOneWidget);
    await tap(tester, RegExp('^Label, Choose'));
    await tester.enterText(find.byType(EditableText).last, 'Sample trip');
    await tester.pumpAndSettle();
    await tap(tester, 'Add');
    await tap(tester, 'Label 4 payments');
    expect(words('Were you on a trip?'), findsNothing);
  });
}
