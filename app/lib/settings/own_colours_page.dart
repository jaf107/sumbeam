import 'package:material_ui/material_ui.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/looks.dart';
import '../look/shades.dart';
import '../look/telling_apart.dart';
import '../look/words.dart';
import '../money/money_store.dart';
import '../shared/big_button.dart';
import '../shared/detail_page.dart';
import '../shared/same_height.dart';
import '../shared/segments.dart';
import '../shared/small_parts.dart';
import '../shared/tap_area.dart';

const _hues = [
  ('Red', 25.0), ('Orange', 52.0), ('Gold', 88.0), ('Lime', 125.0), ('Green', 152.0), //
  ('Teal', 190.0), ('Blue', 250.0), ('Indigo', 278.0), ('Purple', 308.0), ('Pink', 350.0),
];

/// The person picks a hue. The theme still decides how dark each shade is, so text stays easy to read.
class OwnColoursPage extends StatefulWidget {
  const OwnColoursPage({super.key});

  @override
  State<OwnColoursPage> createState() => _OwnColoursPageState();
}

class _OwnColoursPageState extends State<OwnColoursPage> {
  late final LookName _name = MoneyScope.read(context).now.settings.look;
  late Hues _picked = MoneyScope.read(context).now.settings.ownColours[_name] ?? huesOf(_name);
  Part _part = Part.income;

  Look _lookWith(Hues hues) => lookFor(_name, dark: Look.of(context).isDark, own: hues);

  void _pick(double hue) => setState(() => _picked = _picked.withHue(_part, hue));

  void _use() {
    final store = MoneyScope.read(context);
    final settings = store.now.settings;
    Navigator.pop(context);
    store.change(
      store.now.copyWith(settings: settings.copyWith(ownColours: {...settings.ownColours, _name: _picked})),
      notice: 'Your colours are on',
    );
  }

  /// Changes the side the person isn't working on, to the colour that is easiest to tell from theirs.
  void _fix() {
    final other = _part == Part.spending ? Part.income : Part.spending;
    double distance(double hue) {
      final look = _lookWith(_picked.withHue(other, hue));
      return distanceForAll(look.income[1].color, look.spending[1].color);
    }

    final best = _hues.map((h) => h.$2).reduce((a, b) => distance(b) > distance(a) ? b : a);
    setState(() => _picked = _picked.withHue(other, best));
  }

  @override
  Widget build(BuildContext context) {
    final look = _lookWith(_picked);
    final difference = differenceBetween(look.income[1].color, look.spending[1].color);
    return DetailPage(
      title: 'Your own colours',
      children: [
        LookScope(look: look, child: _Example(_part)),
        Segments(
          options: const [
            Segment(Part.income, 'Income'),
            Segment(Part.spending, 'Spending'),
            Segment(Part.main, 'Buttons'),
          ],
          current: _part,
          onChoose: (part) => setState(() => _part = part),
        ),
        _dots(),
        _HueSlider(hue: _picked.hueOf(_part), onChange: _pick),
        Paragraph('Sumbeam sets how dark each shade is, so text stays easy to read.', color: Look.of(context).quietInk),
        // What it says and the buttons under it change while the slider moves.
        SameHeight(index: difference.index, children: [for (final one in Difference.values) _verdict(one)]),
        SameHeight(index: difference.index, children: [for (final one in Difference.values) _buttons(one)]),
      ],
    );
  }

  Widget _verdict(Difference difference) => ListCard(
    children: [
      switch (difference) {
        Difference.same => const ListRow(
          icon: AppIcon.help,
          name: 'Income and spending look the same',
          detail: 'Pick two colours that are further apart',
          needsAnswer: true,
          hasLine: false,
        ),
        Difference.hardForSome => const ListRow(
          icon: AppIcon.eye,
          name: 'Hard to tell apart for some people',
          detail: 'Colour-blind people may mix them up. The plus sign still marks income.',
          hasLine: false,
        ),
        Difference.clear => const ListRow(
          icon: AppIcon.check,
          name: 'Easy to tell apart',
          detail: 'For colour-blind people too',
          hasLine: false,
        ),
      },
    ],
  );

  Widget _buttons(Difference difference) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 12,
    children: [
      if (difference == Difference.same)
        BigButton('Pick the opposite ${_part == Part.spending ? 'for income' : 'for spending'}', onTap: _fix)
      else
        BigButton('Use these colours', onTap: _use),
      if (difference == Difference.hardForSome) BigButton('Fix it for me', isMain: false, onTap: _fix),
    ],
  );

  Widget _dots() => Column(
    spacing: 8,
    children: [
      for (var i = 0; i < _hues.length; i += 5)
        Row(spacing: 8, children: [for (final (name, hue) in _hues.skip(i).take(5)) Expanded(child: _dot(name, hue))]),
    ],
  );

  Widget _dot(String name, double hue) {
    final now = Look.of(context);
    final isChosen = _picked.hueOf(_part) == hue;
    return TapArea(
      onTap: () => _pick(hue),
      label: name,
      isChosen: isChosen,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Column(
          spacing: 6,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _lookWith(_picked.withHue(_part, hue)).strongest(_part),
                boxShadow: isChosen
                    ? [BoxShadow(color: now.ink, spreadRadius: 5), BoxShadow(color: now.page, spreadRadius: 3)]
                    : null,
              ),
            ),
            ShrinkToFit(
              alignment: Alignment.center,
              child: Words(name, size: WordSize.small, heavy: isChosen),
            ),
          ],
        ),
      ),
    );
  }
}

extension on Look {
  Color strongest(Part part) => switch (part) {
    Part.main => main.color,
    Part.income => income[1].color,
    Part.spending => spending[1].color,
  };
}

/// What the colours do in the app.
class _Example extends StatelessWidget {
  const _Example(this.part);

  final Part part;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return ExcludeSemantics(
      child: Container(
        constraints: const BoxConstraints(minHeight: 162),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: look.page,
          borderRadius: BorderRadius.circular(look.corner),
          boxShadow: look.cardShadows,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 12,
          children: part == Part.main
              ? [const Words('Buttons and the plus sign', heavy: true), BigButton('Save', onTap: () {})]
              : [
                  _side('Income', '+৳61,000', look.incomeText, look.income),
                  _side('Spent', '৳24,300', look.spendingText, look.spending),
                ],
        ),
      ),
    );
  }

  Widget _side(String name, String amount, Color color, List<Fill> shades) => Column(
    spacing: 6,
    children: [
      Row(
        children: [
          Expanded(child: Words(name, heavy: true)),
          Words(amount, heavy: true, color: color),
        ],
      ),
      Builder(
        builder: (context) => Row(
          spacing: 4,
          children: [
            for (final (i, width) in const [10, 8, 6, 5, 4].indexed)
              Expanded(
                flex: width,
                child: Container(
                  height: 34,
                  alignment: Alignment.center,
                  decoration: Look.of(context).box(shades[i].color, outlineWidth: 1.5),
                  child: i == 0
                      ? ShrinkToFit(
                          child: Words('Most', size: WordSize.small, heavy: true, color: shades[0].text),
                        )
                      : null,
                ),
              ),
          ],
        ),
      ),
    ],
  );
}

class _HueSlider extends StatelessWidget {
  const _HueSlider({required this.hue, required this.onChange});

  final double hue;
  final ValueChanged<double> onChange;

  static String _near(double hue) {
    double away(double other) {
      final gap = (other - hue).abs();
      return gap > 180 ? 360 - gap : gap;
    }

    return _hues.reduce((a, b) => away(b.$2) < away(a.$2) ? b : a).$1;
  }

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Or slide to any colour', style: wordsStyle(context, WordSize.small, color: look.quietInk)),
        Stack(
          alignment: Alignment.center,
          children: [
            Container(
              height: 14,
              margin: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(7),
                gradient: LinearGradient(colors: [for (var hue = 0.0; hue <= 360; hue += 30) shade(0.68, 0.14, hue)]),
              ),
            ),
            Material(
              type: MaterialType.transparency,
              child: SliderTheme(
                data: SliderThemeData(
                  activeTrackColor: look.page.withValues(alpha: 0),
                  inactiveTrackColor: look.page.withValues(alpha: 0),
                  thumbColor: look.ink,
                  overlayColor: look.ink.withValues(alpha: 0.12),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                child: Slider(
                  max: 359,
                  value: hue,
                  onChanged: (hue) => onChange(hue.roundToDouble()),
                  semanticFormatterCallback: (hue) => 'Close to ${_near(hue).toLowerCase()}',
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
