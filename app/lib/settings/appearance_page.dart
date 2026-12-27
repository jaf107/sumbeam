import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/looks.dart';
import '../look/words.dart';
import '../money/money_store.dart';
import '../shared/detail_page.dart';
import '../shared/open_page.dart';
import '../shared/room.dart';
import '../shared/segments.dart';
import '../shared/small_parts.dart';
import '../shared/tap_area.dart';
import 'account_icons_page.dart';
import 'own_colours_page.dart';
import 'settings.dart';

/// Light or dark, the theme, and how accounts look.
class AppearancePage extends StatelessWidget {
  const AppearancePage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = MoneyScope.of(context);
    final settings = store.now.settings;
    void save(Settings changed, {String? notice}) =>
        store.change(store.now.copyWith(settings: changed), notice: notice);
    final name = themeName(settings.look);
    final device = RoomScope.deviceName(context);
    Widget theme(LookName look) => Expanded(
      child: _ThemeButton(
        look: look,
        own: settings.ownColours[look],
        isChosen: look == settings.look,
        onTap: () => save(settings.copyWith(look: look), notice: '${themeName(look)} is on'),
      ),
    );
    return DetailPage(
      title: 'Appearance',
      children: [
        Segments(
          options: [
            for (final choice in LightOrDark.values) Segment(choice, choice.name.replaceFirst('phone', device)),
          ],
          current: settings.lightOrDark,
          onChoose: (choice) => save(settings.copyWith(lightOrDark: choice)),
        ),
        for (var i = 0; i < LookName.values.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 14,
              children: [for (final look in LookName.values.skip(i).take(2)) theme(look)],
            ),
          ),
        ListCard(
          children: [
            ListRow(
              icon: AppIcon.paint,
              name: 'Your own colours',
              detail: 'For $name: income, spending and buttons',
              hasLine: false,
              hasArrow: true,
              onTap: () => openPage(context, const OwnColoursPage()),
            ),
            ListRow(
              icon: AppIcon.bank,
              name: 'Account icons',
              detail: settings.logoColours.inWords,
              hasArrow: true,
              onTap: () => openPage(context, const AccountIconsPage()),
            ),
            // Last, because it isn't always there.
            if (settings.ownColours.containsKey(settings.look))
              ListRow(
                icon: AppIcon.back,
                name: 'Go back to $name’s colours',
                hasArrow: true,
                onTap: () => save(
                  settings.copyWith(ownColours: {...settings.ownColours}..remove(settings.look)),
                  notice: '$name’s own colours are back',
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// A theme as a tiny screen, with its name below.
class _ThemeButton extends StatelessWidget {
  const _ThemeButton({required this.look, required this.own, required this.isChosen, required this.onTap});

  final LookName look;
  final Hues? own;
  final bool isChosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final now = Look.of(context);
    final hint = own == null ? themeHint(look) : 'Your colours';
    return TapArea(
      onTap: onTap,
      label: '${themeName(look)}, $hint',
      isChosen: isChosen,
      child: Padding(
        // Room for the ring around the chosen one.
        padding: const EdgeInsets.all(6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            _TinyScreen(
              lookFor(look, dark: now.isDark, own: own),
              isChosen: isChosen,
            ),
            Row(
              spacing: 6,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Words(themeName(look), heavy: true),
                      Text(hint, style: wordsStyle(context, WordSize.small, color: now.quietInk)),
                    ],
                  ),
                ),
                Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isChosen ? now.ink : null,
                    border: isChosen ? null : Border.all(color: now.quietInk, width: 2),
                  ),
                  child: isChosen ? LineIcon(AppIcon.check, size: 18, color: now.page, thickness: 2.6) : null,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TinyScreen extends StatelessWidget {
  const _TinyScreen(this.look, {required this.isChosen});

  final Look look;
  final bool isChosen;

  @override
  Widget build(BuildContext context) {
    final now = Look.of(context);
    final bars = [
      (14.0, look.spending[2]),
      (30.0, look.income[1]),
      (9.0, look.spending[3]),
      (22.0, look.spending[1]),
      (12.0, look.spending[3]),
      (34.0, look.spending[0]),
      (17.0, look.spending[2]),
    ];
    final tiles = [(10, look.income[0]), (6, look.spending[1]), (4, look.spending[2]), (3, look.spending[3])];
    return LookScope(
      look: look,
      child: Container(
        height: 148,
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: look.page,
          borderRadius: BorderRadius.circular(look.corner),
          boxShadow: isChosen
              ? [BoxShadow(color: now.ink, spreadRadius: 6), BoxShadow(color: now.page, spreadRadius: 3)]
              : [BoxShadow(color: now.line, spreadRadius: 1)],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              spacing: 6,
              children: [
                const Expanded(
                  child: ShrinkToFit(child: Words('৳48,200', size: WordSize.heading, heavy: true)),
                ),
                Container(width: 20, height: 20, decoration: look.box(look.main.color, outlineWidth: 1.5)),
              ],
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: 4,
              children: [
                for (final (height, fill) in bars)
                  Expanded(
                    child: Container(height: height, decoration: look.box(fill.color, corner: 2, outlineWidth: 1.5)),
                  ),
              ],
            ),
            Row(
              spacing: 4,
              children: [
                for (final (width, fill) in tiles)
                  Expanded(
                    flex: width,
                    child: Container(height: 38, decoration: look.box(fill.color, corner: 5, outlineWidth: 1.5)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
