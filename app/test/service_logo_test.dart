import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/look/service_logo.dart';
import 'package:sumbeam/look/svg_path.dart';

import 'support.dart';

void main() {
  setUpAll(loadFonts);

  test('every shape of a logo lies on its square', () {
    for (final logo in ServiceLogo.values) {
      final square = Offset.zero & Size.square(logo.side);
      for (final (_, drawing) in logo.shapes) {
        final shape = pathFromSvg(drawing).getBounds();
        expect(shape.isEmpty, isFalse);
        expect(square.expandToInclude(shape), square, reason: '$logo $shape');
      }
    }
  });

  /// The real icons in sight.
  Set<ServiceLogo> logos(WidgetTester tester) => {
    for (final icon in tester.widgetList<ServiceIcon>(find.byType(ServiceIcon))) icon.logo,
  };

  testWidgets('Settings shows Gmail and Google with their own icons', (tester) async {
    await openApp(tester);
    await tap(tester, 'Settings and your account');
    await scrollTo(tester, button(RegExp('^Gmail')));
    expect(logos(tester), {ServiceLogo.gmail});
    await scrollTo(tester, button(RegExp('^How you sign in')));
    await tap(tester, RegExp('^How you sign in'));
    expect(logos(tester), contains(ServiceLogo.google));
  });
}
