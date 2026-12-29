import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/tone.dart';
import '../look/words.dart';
import 'choice_sheet.dart';
import 'tap_area.dart';

/// Slides up many choices as large icons, three in a row. The last one, "New", adds one that isn't there.
Future<void> showPicks(
  BuildContext context, {
  required String title,
  String? text,
  Tone tone = Tone.nothing,
  required List<SheetChoice> choices,
  VoidCallback? onNew,
}) => showSheet(
  context,
  title: title,
  text: text,
  content: (sheet) {
    final all = [...choices, if (onNew != null) SheetChoice(name: 'New', icon: AppIcon.plus, onTap: onNew)];
    final inRow = hasLargeText(sheet) ? 2 : 3;
    final hasHelp = choices.any((choice) => choice.help != null);
    return Column(
      spacing: 8,
      children: [
        for (var i = 0; i < all.length; i += inRow)
          Row(
            spacing: 8,
            children: [
              for (var j = i; j < i + inRow; j++)
                Expanded(
                  child: j < all.length
                      ? _Pick(all[j], tone: j < choices.length ? tone : Tone.nothing, hasHelp: hasHelp, sheet: sheet)
                      : const SizedBox(),
                ),
            ],
          ),
      ],
    );
  },
);

class _Pick extends StatelessWidget {
  const _Pick(this.choice, {required this.tone, required this.hasHelp, required this.sheet});

  final SheetChoice choice;
  final Tone tone;

  /// Every pick keeps room for two lines of help, even without any, so the rows stay even.
  final bool hasHelp;

  /// The sheet closes before the choice does its own work, which may open the next one.
  final BuildContext sheet;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final fill = choice.isChosen ? look.main : tone.soft(look);
    return TapArea(
      onTap: () {
        Navigator.pop(sheet);
        choice.onTap();
      },
      label: choice.name,
      isChosen: choice.isChosen,
      child: Container(
        constraints: const BoxConstraints(minHeight: 88),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        decoration: look.box(fill.color),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 8,
          children: [
            LineIcon(choice.icon ?? AppIcon.tag, size: 28, color: fill.text, thickness: 2),
            ShrinkToFit(
              alignment: Alignment.center,
              child: Words(choice.name, heavy: true, color: fill.text),
            ),
            if (hasHelp)
              SizedBox(
                height: MediaQuery.textScalerOf(context).scale(2 * 18),
                child: _Help(choice.help ?? '', color: fill.text),
              ),
          ],
        ),
      ),
    );
  }
}

class _Help extends StatelessWidget {
  const _Help(this.text, {required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final style = wordsStyle(context, WordSize.small, color: color);
    return Text(
      text,
      style: style,
      strutStyle: evenLines(style),
      textAlign: TextAlign.center,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
  }
}
