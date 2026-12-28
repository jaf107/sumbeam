import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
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
}
