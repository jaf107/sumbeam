import 'package:flutter/widgets.dart';

import 'look.dart';

/// The only text sizes in the app. Each one is thin or heavy, never in between.
enum WordSize { huge, title, sheet, heading, body, small }

/// Text in the theme's font, with digits of equal width so amounts line up.
class Words extends StatelessWidget {
  const Words(
    this.text, {
    super.key,
    this.size = WordSize.body,
    this.heavy = false,
    this.color,
    this.align,
    this.lines = 1,
  });

  final String text;
  final WordSize size;
  final bool heavy;

  /// The theme's ink when left out.
  final Color? color;
  final TextAlign? align;

  /// How many lines it may take before it is cut off.
  final int lines;

  @override
  Widget build(BuildContext context) {
    final style = wordsStyle(context, size, heavy: heavy, color: color);
    return Text.rich(
      _span(text, style),
      maxLines: lines,
      overflow: TextOverflow.ellipsis,
      softWrap: lines > 1,
      textAlign: align,
      strutStyle: evenLines(style),
    );
  }
}

/// The taka sign is a little smaller and thinner than the digits after it.
TextSpan _span(String text, TextStyle style) => TextSpan(
  style: style,
  children: [
    for (final (i, part) in text.split('৳').indexed) ...[
      if (i > 0)
        TextSpan(
          text: '৳',
          style: TextStyle(fontSize: style.fontSize! * 0.82, fontWeight: FontWeight.w500, letterSpacing: 0),
        ),
      TextSpan(text: part),
    ],
  ],
);

/// Small text that may run over several lines, such as the second line of a row.
class SmallText extends StatelessWidget {
  const SmallText(this.text, {super.key, this.heavy = false, this.color});

  final String text;
  final bool heavy;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final style = wordsStyle(context, WordSize.small, heavy: heavy, color: color);
    return Text(text, style: style, strutStyle: evenLines(style));
  }
}

/// Text that may run over several lines.
class Paragraph extends StatelessWidget {
  const Paragraph(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final style = wordsStyle(context, WordSize.body, color: color);
    return Text.rich(_span(text, style), strutStyle: evenLines(style));
  }
}

/// Keeps every line the same height, whether or not it holds a taka sign. That sign comes from a taller font.
StrutStyle evenLines(TextStyle style) => StrutStyle.fromTextStyle(style, forceStrutHeight: true);

/// Whether the person set their phone's text so large that things side by side should go below each other.
bool hasLargeText(BuildContext context) => MediaQuery.textScalerOf(context).scale(10) > 14;

/// Shrinks its child instead of cutting it off, for amounts that must be read in full.
class ShrinkToFit extends StatelessWidget {
  const ShrinkToFit({super.key, this.alignment = Alignment.centerLeft, required this.child});

  final Alignment alignment;
  final Widget child;

  @override
  Widget build(BuildContext context) => FittedBox(fit: BoxFit.scaleDown, alignment: alignment, child: child);
}

/// How wide heavy [Words] would be, without drawing them.
double widthOf(BuildContext context, String text, WordSize size) {
  final painter = TextPainter(
    text: _span(text, wordsStyle(context, size, heavy: true)),
    textDirection: TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(context),
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

TextStyle wordsStyle(BuildContext context, WordSize size, {bool heavy = false, Color? color}) {
  final (fontSize, lineHeight, spacing) = switch (size) {
    WordSize.huge => (50.0, 56.0, -2.0),
    WordSize.title => (28.0, 34.0, -0.8),
    WordSize.sheet => (20.0, 27.0, -0.3),
    WordSize.heading => (17.0, 24.0, -0.2),
    WordSize.body => (15.0, 21.0, 0.0),
    WordSize.small => (13.0, 18.0, 0.0),
  };
  final look = Look.of(context);
  return TextStyle(
    fontFamily: look.font,
    fontFamilyFallback: const ['NotoSansBengali'],
    fontSize: fontSize,
    height: lineHeight / fontSize,
    letterSpacing: spacing,
    leadingDistribution: TextLeadingDistribution.even,
    fontWeight: heavy ? FontWeight.w700 : FontWeight.w500,
    fontFeatures: const [FontFeature.tabularFigures()],
    color: color ?? look.ink,
    decoration: TextDecoration.none,
  );
}
