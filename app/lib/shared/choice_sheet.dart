import 'package:material_ui/material_ui.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/account.dart';
import 'account_icon.dart';
import 'big_button.dart';
import 'room.dart';
import 'small_window.dart';
import 'tap_area.dart';

class SheetChoice {
  const SheetChoice({
    required this.name,
    required this.icon,
    this.account,
    this.fill,
    this.isChosen = false,
    this.help,
    required this.onTap,
  });

  final String name;

  /// A few words under the name that say what it is for.
  final String? help;

  /// Null leaves its place empty.
  final AppIcon? icon;

  /// Shows this account's logo, if we have it.
  final Account? account;

  /// The button's own colour, when that is what the choice is about.
  final Fill? fill;
  final bool isChosen;
  final VoidCallback onTap;
}

/// Slides up a few choices, two in a row. It closes itself after a tap.
Future<void> showChoices(
  BuildContext context, {
  required String title,
  String? text,
  required List<SheetChoice> choices,
}) => showSheet(
  context,
  title: title,
  text: text,
  content: (sheet) => ChoiceButtons(choices, onTap: () => Navigator.pop(sheet)),
);

/// The choices on such a sheet, two in a row.
class ChoiceButtons extends StatelessWidget {
  const ChoiceButtons(this.choices, {super.key, this.onTap});

  final List<SheetChoice> choices;

  /// Called before the choice's own.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Column(
    spacing: 8,
    children: [
      for (var i = 0; i < choices.length; i += 2)
        // Both are as high when one name needs a second line.
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              for (final choice in choices.skip(i).take(2))
                Expanded(
                  child: _ChoiceButton(
                    choice,
                    onTap: () {
                      onTap?.call();
                      choice.onTap();
                    },
                  ),
                ),
            ],
          ),
        ),
    ],
  );
}

/// Asks one question. Every answer is a button of its own, and the first may be the main one.
Future<void> showQuestion(
  BuildContext context, {
  required String title,
  required String text,
  bool firstIsMain = false,

  /// The answer that deletes or ends something, shown in red.
  String? destructive,
  required List<(String, VoidCallback)> answers,
}) => showSheet(
  context,
  title: title,
  text: text,
  content: (sheet) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [
      for (final (i, (name, onTap)) in answers.indexed)
        BigButton(
          name,
          isMain: firstIsMain && i == 0,
          isDestructive: name == destructive,
          onTap: () {
            Navigator.pop(sheet);
            onTap();
          },
        ),
    ],
  ),
);

/// Slides up a sheet with a title, or opens a small window on a wide screen. The others in this file are made with it.
Future<void> showSheet(BuildContext context, {required String title, String? text, required WidgetBuilder content}) {
  final look = Look.of(context);
  if (Room.of(context).isWide) {
    return openChoiceWindow(context, (window) => _SheetContent(title: title, text: text, content: content));
  }
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: look.page,
    barrierColor: look.veil,
    elevation: 0,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (sheet) => LookScope(
      look: look,
      child: _SheetContent(title: title, text: text, content: content),
    ),
  );
}

class _SheetContent extends StatelessWidget {
  const _SheetContent({required this.title, required this.text, required this.content});

  final String title;
  final String? text;
  final WidgetBuilder content;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(20, 22, 20, MediaQuery.paddingOf(context).bottom + 24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(header: true, child: Text(title, style: wordsStyle(context, WordSize.sheet, heavy: true))),
        if (text case final text?)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Paragraph(text, color: Look.of(context).quietInk),
          ),
        const SizedBox(height: 14),
        content(context),
      ],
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
    final fill = choice.fill ?? (choice.isChosen ? look.main : Fill(look.tint, look.ink));
    final icon = choice.icon == null
        ? const SizedBox.square(dimension: 20)
        : LineIcon(choice.icon!, size: 20, color: fill.text);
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
            if (choice.account case final account?) AccountIcon(account, size: 26, plain: icon) else icon,
            Expanded(child: Words(choice.name, heavy: true, color: fill.text, lines: 2)),
          ],
        ),
      ),
    );
  }
}
