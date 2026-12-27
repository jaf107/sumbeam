import 'package:flutter/widgets.dart';

/// A shade to fill a shape with, and the colour of the text on top of it.
class Fill {
  const Fill(this.color, this.text);

  final Color color;
  final Color text;
}

/// Everything a theme decides: colours, corners, outlines and the font.
///
/// Screens never name a colour themselves. They ask for `Look.of(context).ink`, so a new theme
/// changes every screen at once. The themes are in `looks.dart`.
class Look {
  const Look({
    required this.name,
    required this.isDark,
    required this.font,
    required this.corner,
    required this.innerCorner,
    required this.page,
    required this.ink,
    required this.quietInk,
    required this.line,
    required this.tint,
    required this.card,
    required this.main,
    required this.income,
    required this.spending,
    required this.incomeText,
    required this.spendingText,
    required this.softIncome,
    required this.softSpending,
    required this.softMoved,
    required this.moved,
    required this.movedText,
    required this.axis,
    required this.alert,
    required this.alertText,
    required this.chosen,
    required this.chosenTab,
    required this.bar,
    required this.barIsGlass,
    required this.topBar,
    required this.veil,
    required this.outline,
    required this.barShadows,
    required this.addShadows,
    required this.cardShadows,
  });

  final String name;
  final bool isDark;
  final String font;

  /// How round boxes are, and how round a box inside a box is.
  final double corner;
  final double innerCorner;

  final Color page;
  final Color ink;
  final Color quietInk;
  final Color line;
  final Color tint;
  final Color card;

  /// The strongest colour, for the Add button and the choice that is on.
  final Fill main;

  /// Five shades each, strongest first. More money gets a stronger shade.
  final List<Fill> income;
  final List<Fill> spending;
  final Color incomeText;
  final Color spendingText;

  /// Quiet enough to fill a whole button, with the colour still in its words.
  final Fill softIncome;
  final Fill softSpending;
  final Fill softMoved;

  /// For money that only moved between the person's own accounts.
  final Fill moved;
  final Color movedText;
  final Color axis;

  /// Only for something that needs an answer.
  final Color alert;
  final Color alertText;

  final Fill chosen;
  final Fill chosenTab;

  final Color bar;
  final bool barIsGlass;
  final Color topBar;
  final Color veil;

  /// Bold draws a dark line around everything. The other themes have none.
  final Color? outline;
  final List<BoxShadow> barShadows;
  final List<BoxShadow> addShadows;
  final List<BoxShadow> cardShadows;

  /// Behind the row whose page is open beside the list.
  Color get openRow => Color.alphaBlend(main.color.withValues(alpha: outline == null ? 0.12 : 0.3), card);

  /// The box most things sit in.
  BoxDecoration box(Color color, {double? corner, double outlineWidth = 2}) => BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(corner ?? this.corner),
    border: outline == null ? null : Border.all(color: outline!, width: outlineWidth),
  );

  static Look of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<LookScope>()!.look;
}

/// Hands one [Look] to every widget below it.
class LookScope extends InheritedWidget {
  const LookScope({super.key, required this.look, required super.child});

  final Look look;

  @override
  bool updateShouldNotify(LookScope old) => old.look != look;
}
