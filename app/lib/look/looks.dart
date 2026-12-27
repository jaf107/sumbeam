import 'package:flutter/widgets.dart';

import 'look.dart';
import 'shades.dart';

/// The themes a person can choose from.
enum LookName { sumbeam, bold, tide, dusk }

/// The parts of a theme that can get a colour of the person's own.
enum Part { main, income, spending }

/// A theme's three colours, each as a place on the colour circle, from 0 to 360.
class Hues {
  const Hues({required this.main, required this.income, required this.spending});

  final double main;
  final double income;
  final double spending;

  double hueOf(Part part) => switch (part) {
    Part.main => main,
    Part.income => income,
    Part.spending => spending,
  };

  Hues withHue(Part part, double hue) => Hues(
    main: part == Part.main ? hue : main,
    income: part == Part.income ? hue : income,
    spending: part == Part.spending ? hue : spending,
  );
}

/// Builds a theme, with the person's own colours if they picked some.
Look lookFor(LookName name, {required bool dark, Hues? own}) => own == null
    ? _built[(name, dark)] ??= _build(_recipes[name]!, dark, huesOf(name))
    : _build(_recipes[name]!, dark, own);

final _built = <(LookName, bool), Look>{};

Hues huesOf(LookName name) => _recipes[name]!.hues;
String themeName(LookName name) => _recipes[name]!.name;

/// Its two colours in words, such as "Green and red".
String themeHint(LookName name) => _recipes[name]!.hint;

/// What makes one theme different from another.
class _Recipe {
  const _Recipe({
    required this.name,
    required this.hint,
    this.isBold = false,
    this.font = 'Manrope',
    this.corner = 10,
    required this.hues,
    required this.light,
    required this.dark,
    this.lightShades,
    this.darkShades,
  });

  final String name;
  final String hint;
  final bool isBold;
  final String font;
  final double corner;
  final Hues hues;
  final _Paper light;
  final _Paper dark;

  /// Only the Sumbeam theme has shades picked by hand. The others are worked out from the hues.
  final _HandPicked? lightShades;
  final _HandPicked? darkShades;
}

/// The page and what is written on it.
class _Paper {
  const _Paper({
    required this.page,
    required this.ink,
    required this.quietInk,
    required this.line,
    required this.tint,
    required this.card,
  });

  final Color page;
  final Color ink;
  final Color quietInk;
  final Color line;
  final Color tint;
  final Color card;
}

class _HandPicked {
  const _HandPicked({required this.main, required this.income, required this.spending});

  final Fill main;
  final List<Color> income;
  final List<Color> spending;
}

const _white = Color(0xffffffff);
const _black = Color(0xff000000);
const _soot = Color(0xff141210);
const _cream = Color(0xfffff3e6);

const _recipes = {
  LookName.sumbeam: _Recipe(
    name: 'Sumbeam',
    hint: 'Green and red',
    hues: Hues(main: 172, income: 166, spending: 22),
    light: _Paper(
      page: Color(0xfffbfcfa),
      ink: Color(0xff10241f),
      quietInk: Color(0xff53645e),
      line: Color(0xffdde6e1),
      tint: Color(0xffe8f1ed),
      card: _white,
    ),
    dark: _Paper(
      page: Color(0xff0c1714),
      ink: Color(0xffeef5f1),
      quietInk: Color(0xff9db0a9),
      line: Color(0xff22332d),
      tint: Color(0xff1d302a),
      card: Color(0xff14231e),
    ),
    lightShades: _HandPicked(
      main: Fill(Color(0xff0d4236), _white),
      income: [Color(0xff0d4236), Color(0xff24705d), Color(0xff5f9f8b), Color(0xffa9cfc1), Color(0xffd3e6de)],
      spending: [Color(0xff74131f), Color(0xff9c1f29), Color(0xffd9827f), Color(0xffefb9b5), Color(0xfff8dfdc)],
    ),
    darkShades: _HandPicked(
      main: Fill(Color(0xff8fdcc0), Color(0xff0c1714)),
      income: [Color(0xff8fdcc0), Color(0xff56b193), Color(0xff33705d), Color(0xff24503f), Color(0xff1b3a30)],
      spending: [Color(0xfff5a6a1), Color(0xffd96a68), Color(0xff8f3b3e), Color(0xff5c2b2f), Color(0xff40221f)],
    ),
  ),
  LookName.bold: _Recipe(
    name: 'Bold',
    hint: 'Blue and coral',
    isBold: true,
    font: 'Outfit',
    corner: 8,
    hues: Hues(main: 97, income: 262, spending: 27),
    light: _Paper(
      page: _cream,
      ink: _soot,
      quietInk: Color(0xff5f564a),
      line: Color(0xffd8c9b4),
      tint: _white,
      card: _white,
    ),
    dark: _Paper(
      page: Color(0xff1d1a24),
      ink: _cream,
      quietInk: Color(0xffbbb0a6),
      line: Color(0xff443d4d),
      tint: Color(0xff2b2634),
      card: Color(0xff2b2634),
    ),
  ),
  LookName.tide: _Recipe(
    name: 'Tide',
    hint: 'Blue and orange',
    hues: Hues(main: 262, income: 250, spending: 52),
    light: _Paper(
      page: Color(0xfffafbfd),
      ink: Color(0xff13203a),
      quietInk: Color(0xff54617a),
      line: Color(0xffdde3ee),
      tint: Color(0xffe9eef7),
      card: _white,
    ),
    dark: _Paper(
      page: Color(0xff0c1220),
      ink: Color(0xffedf2fb),
      quietInk: Color(0xff9dabc4),
      line: Color(0xff222c42),
      tint: Color(0xff1c2740),
      card: Color(0xff131b2e),
    ),
  ),
  LookName.dusk: _Recipe(
    name: 'Dusk',
    hint: 'Gold and purple',
    corner: 16,
    hues: Hues(main: 318, income: 88, spending: 308),
    light: _Paper(
      page: Color(0xfffcfaf6),
      ink: Color(0xff2a2028),
      quietInk: Color(0xff695d66),
      line: Color(0xffe9e1dc),
      tint: Color(0xfff3ece6),
      card: _white,
    ),
    dark: _Paper(
      page: Color(0xff17121a),
      ink: Color(0xfff6f0f3),
      quietInk: Color(0xffb3a6b0),
      line: Color(0xff322938),
      tint: Color(0xff2b2331),
      card: Color(0xff201924),
    ),
  ),
};

/// Lightness and strength of the five shades, strongest first. Dark mode turns them around:
/// there, lighter stands out more.
const _calmLight = [(0.33, 0.1), (0.48, 0.13), (0.67, 0.12), (0.83, 0.075), (0.91, 0.035)];
const _calmDark = [(0.86, 0.1), (0.7, 0.13), (0.46, 0.1), (0.37, 0.075), (0.29, 0.045)];
const _boldLight = [(0.66, 0.2), (0.74, 0.17), (0.81, 0.12), (0.88, 0.075), (0.94, 0.035)];
const _boldDark = [(0.72, 0.18), (0.62, 0.18), (0.5, 0.13), (0.41, 0.1), (0.33, 0.07)];

/// Blue, or purple or teal when income or spending is close to blue already.
double _movedHue(Hues hues) {
  bool isFarFrom(double hue, double other) => (((hue - other) % 360 + 540) % 360 - 180).abs() >= 45;
  const choices = [255.0, 305.0, 195.0];
  return choices.firstWhere((hue) => isFarFrom(hue, hues.income) && isFarFrom(hue, hues.spending), orElse: () => 255);
}

Look _build(_Recipe recipe, bool dark, Hues hues) {
  final paper = dark ? recipe.dark : recipe.light;
  final picked = dark ? recipe.darkShades : recipe.lightShades;
  final bold = recipe.isBold;
  final steps = bold ? (dark ? _boldDark : _boldLight) : (dark ? _calmDark : _calmLight);

  // The two strongest shades need their own text colour. The other three are close to the page.
  final onStrong = bold ? _soot : (dark ? paper.page : _white);
  List<Fill> fills(List<Color> colors) => [
    for (final (i, color) in colors.indexed) Fill(color, i < 2 ? onStrong : paper.ink),
  ];
  List<Color> shades(double hue) => [for (final (light, strength) in steps) shade(light, strength, hue)];

  // Shades picked by hand only fit the theme's own hue.
  final income = fills((hues.income == recipe.hues.income ? picked?.income : null) ?? shades(hues.income));
  final spending = fills((hues.spending == recipe.hues.spending ? picked?.spending : null) ?? shades(hues.spending));
  final moved = fills(shades(_movedHue(hues)));
  Fill soft(List<Fill> shades) => Fill(shades.last.color, bold ? shades.last.text : shades.first.color);
  final main =
      (hues.main == recipe.hues.main ? picked?.main : null) ??
      (bold
          ? Fill(shade(0.88, 0.17, hues.main), _soot)
          : dark
          ? Fill(shade(0.86, 0.09, hues.main), paper.page)
          : Fill(shade(0.33, 0.09, hues.main), _white));

  final outline = bold ? (dark ? _cream : _soot) : null;
  final hardShadow = dark ? _black : _soot;
  const night = Color(0xff10241f);

  return Look(
    name: recipe.name,
    isDark: dark,
    font: recipe.font,
    corner: recipe.corner,
    innerCorner: bold ? 6 : (recipe.corner == 16 ? 13 : 8),
    page: paper.page,
    ink: paper.ink,
    quietInk: paper.quietInk,
    line: paper.line,
    tint: paper.tint,
    card: paper.card,
    main: main,
    income: income,
    spending: spending,
    incomeText: bold ? shade(dark ? 0.78 : 0.48, 0.19, hues.income) : income[1].color,
    spendingText: bold
        ? shade(dark ? 0.76 : 0.51, 0.19, hues.spending)
        : dark
        ? shade(0.74, 0.13, hues.spending)
        : spending[1].color,
    softIncome: soft(income),
    softSpending: soft(spending),
    softMoved: soft(moved),
    moved: moved.first,
    movedText: bold ? shade(dark ? 0.78 : 0.48, 0.19, _movedHue(hues)) : moved[dark ? 0 : 1].color,
    axis: dark ? const Color(0xff5b6a66) : const Color(0xffa9b8b1),
    alert: bold ? const Color(0xffff7ac2) : const Color(0xffffb02e),
    alertText: night,
    chosen: bold ? main : Fill(paper.page, paper.ink),
    chosenTab: bold ? main : Fill(dark ? _white.withValues(alpha: 0.13) : night.withValues(alpha: 0.09), paper.ink),
    bar: bold ? paper.card : paper.page.withValues(alpha: dark ? 0.8 : 0.7),
    barIsGlass: !bold,
    topBar: bold ? paper.page : paper.page.withValues(alpha: 0.88),
    veil: dark ? _black.withValues(alpha: 0.62) : night.withValues(alpha: 0.42),
    outline: outline,
    barShadows: bold
        ? [BoxShadow(color: hardShadow, offset: const Offset(3, 4))]
        : [
            BoxShadow(
              color: (dark ? _black : night).withValues(alpha: 0.18),
              offset: const Offset(0, 8),
              blurRadius: 26,
            ),
          ],
    addShadows: bold
        ? [BoxShadow(color: hardShadow, offset: const Offset(3, 4))]
        : [
            BoxShadow(
              color: night.withValues(alpha: 0.22),
              offset: const Offset(0, 8),
              blurRadius: 26,
              blurStyle: BlurStyle.outer,
            ),
          ],
    cardShadows: bold
        ? [
            BoxShadow(color: hardShadow, offset: const Offset(4, 4), spreadRadius: 1),
            BoxShadow(color: outline!, spreadRadius: 2),
          ]
        : [BoxShadow(color: paper.line, spreadRadius: 1)],
  );
}
