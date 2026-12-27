import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/look/icons.dart';
import 'package:sumbeam/look/look.dart';
import 'package:sumbeam/look/looks.dart';
import 'package:sumbeam/look/shades.dart';
import 'package:sumbeam/look/svg_path.dart';
import 'package:sumbeam/look/tone.dart';

void main() {
  test('worked-out shades are the ones in the design', () {
    expect(shade(0.88, 0.17, 97), const Color(0xfff7d731));
    expect(shade(0.66, 0.2, 262), const Color(0xff528dff));
    expect(shade(0.94, 0.035, 27), const Color(0xfffde5e2));
  });

  for (final name in LookName.values) {
    for (final dark in [false, true]) {
      final look = lookFor(name, dark: dark);
      group('${look.name} in ${dark ? 'dark' : 'light'}', () {
        test('text can be read on what is behind it', () {
          final pairs = {
            'ink on the page': (look.ink, look.page),
            'ink on a card': (look.ink, look.card),
            'ink on a tint': (look.ink, look.tint),
            'quiet ink on the page': (look.quietInk, look.page),
            'quiet ink on a card': (look.quietInk, look.card),
            'income on a card': (look.incomeText, look.card),
            'spending on a card': (look.spendingText, look.card),
            'the Add button': (look.main.text, look.main.color),
            'the alert': (look.alertText, look.alert),
            for (final tone in Tone.values) ...{
              '${tone.name} words': (tone.text(look), look.card),
              '${tone.name} words on the page': (tone.text(look), look.page),
              '${tone.name} button': (tone.soft(look).text, tone.soft(look).color),
              '${tone.name} spot': (tone.strong(look).text, tone.strong(look).color),
            },
            for (final (i, fill) in [...look.income, ...look.spending].indexed) 'shade $i': (fill.text, fill.color),
          };
          // 4.5 is what the accessibility guidelines (WCAG AA) ask for small text.
          pairs.forEach((what, pair) => expect(_contrast(pair.$1, pair.$2), greaterThanOrEqualTo(4.5), reason: what));
        });

        test('a stronger shade stands out more from the page', () {
          for (final shades in [look.income, look.spending]) {
            final contrasts = [for (final Fill(:color) in shades) _contrast(color, look.page)];
            expect(contrasts, [...contrasts]..sort((a, b) => b.compareTo(a)));
          }
        });
      });
    }
  }

  test('every icon stays inside its square', () {
    for (final icon in AppIcon.values) {
      final bounds = pathFromSvg(icon.drawing).getBounds();
      expect(
        const Rect.fromLTRB(1, 1, 23, 23).expandToInclude(bounds),
        const Rect.fromLTRB(1, 1, 23, 23),
        reason: '$icon',
      );
    }
  });
}

/// From 1 (the same colour) to 21 (black on white).
double _contrast(Color a, Color b) {
  final (one, two) = (a.computeLuminance(), b.computeLuminance());
  return one > two ? (one + 0.05) / (two + 0.05) : (two + 0.05) / (one + 0.05);
}
