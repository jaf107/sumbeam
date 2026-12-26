import 'package:material_ui/material_ui.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import 'tap_area.dart';

class SheetChoice {
  const SheetChoice({required this.name, required this.icon, this.isChosen = false, required this.onTap});

  final String name;
  final AppIcon icon;
  final bool isChosen;
  final VoidCallback onTap;
}

/// Slides up a few choices, two in a row. It closes itself after a tap.
Future<void> showChoices(BuildContext context, {required String title, required List<SheetChoice> choices}) {
  final look = Look.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: look.page,
    barrierColor: look.veil,
    elevation: 0,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (sheet) => LookScope(
      look: look,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 22, 20, MediaQuery.paddingOf(sheet).bottom + 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 14,
          children: [
            Semantics(header: true, child: Words(title, size: WordSize.sheet, heavy: true)),
            Column(
              spacing: 8,
              children: [
                for (var i = 0; i < choices.length; i += 2)
                  Row(
                    spacing: 8,
                    children: [
                      for (final choice in choices.skip(i).take(2))
                        Expanded(
                          child: _ChoiceButton(
                            choice,
                            onTap: () {
                              Navigator.pop(sheet);
                              choice.onTap();
                            },
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _ChoiceButton extends StatelessWidget {
  const _ChoiceButton(this.choice, {required this.onTap});

  final SheetChoice choice;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final fill = choice.isChosen ? look.main : Fill(look.tint, look.ink);
    return TapArea(
      onTap: onTap,
      label: choice.name,
      isChosen: choice.isChosen,
      child: Container(
        constraints: const BoxConstraints(minHeight: 50),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: look.box(fill.color),
        child: Row(
          spacing: 10,
          children: [
            LineIcon(choice.icon, size: 20, color: fill.text),
            Expanded(child: Words(choice.name, heavy: true, color: fill.text)),
          ],
        ),
      ),
    );
  }
}
