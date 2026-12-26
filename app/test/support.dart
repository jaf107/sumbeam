import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/app.dart';
import 'package:sumbeam/home/home_data.dart';
import 'package:sumbeam/look/looks.dart';
import 'package:sumbeam/made_up/december.dart';

/// Loads the real fonts, since tests otherwise draw every letter as a box and nothing has its true width.
Future<void> loadFonts() async {
  for (final family in ['Manrope', 'Outfit', 'NotoSansBengali']) {
    final loader = FontLoader(family);
    for (final weight in ['Medium', 'Bold']) {
      loader.addFont(rootBundle.load('fonts/$family-$weight.ttf'));
    }
    await loader.load();
  }
}

/// Opens the app on a phone the size of an iPhone 14.
Future<void> openApp(
  WidgetTester tester, {
  HomeData? data,
  LookName look = LookName.sumbeam,
  bool dark = false,
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  tester.view
    ..physicalSize = size * 2
    ..devicePixelRatio = 2
    ..padding = const FakeViewPadding(top: 47 * 2, bottom: 34 * 2);
  tester.platformDispatcher
    ..platformBrightnessTestValue = dark ? Brightness.dark : Brightness.light
    ..textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  await tester.pumpWidget(SumbeamApp(data: data ?? december, look: look));
  await tester.pumpAndSettle();
}
