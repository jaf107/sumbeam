import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/categories.dart';
import 'same_height.dart';
import 'tap_area.dart';
import 'text_box.dart';
import 'typing_page.dart';

/// Asks for the name and the icon of something the person adds, such as a category of their own.
class AskNameAndIcon extends StatefulWidget {
  const AskNameAndIcon({
    super.key,
    required this.title,
    required this.help,
    required this.hint,
    required this.taken,
    required this.onSave,
  });

  final String title;
  final String help;
  final String hint;

  /// Names that already exist, so they can't be used again.
  final List<String> taken;

  /// Called after this page has closed.
  final void Function(String name, AppIcon icon) onSave;

  @override
  State<AskNameAndIcon> createState() => _AskNameAndIconState();
}

class _AskNameAndIconState extends State<AskNameAndIcon> {
  static const _longest = 40;

  final _typed = TextEditingController();
  AppIcon _icon = iconsToPick.first;

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  void _save() {
    final name = _typed.text.trim();
    Navigator.pop(context);
    widget.onSave(name, _icon);
  }

  @override
  Widget build(BuildContext context) {
    const tooLong = 'A shorter name is easier to find.';
    const isThere = 'You already have this one.';
    final look = Look.of(context);
    final name = _typed.text.trim();
    final isTaken = widget.taken.any((one) => one.toLowerCase() == name.toLowerCase());
    final isLong = name.length > _longest;
    return TypingPage(
      saveName: 'Add',
      onSave: name.isEmpty || isTaken || isLong ? null : _save,
      children: [
        Semantics(
          header: true,
          child: ShrinkToFit(child: Words(widget.title, size: WordSize.title, heavy: true)),
        ),
        SteadyText(isTaken ? isThere : (isLong ? tooLong : widget.help), others: [isThere, tooLong, widget.help]),
        TextBox(
          controller: _typed,
          label: widget.title,
          hint: widget.hint,
          startsOpen: true,
          onChanged: () => setState(() {}),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final icon in iconsToPick)
              TapArea(
                onTap: () => setState(() => _icon = icon),
                label: 'Icon: ${icon.name}',
                isChosen: icon == _icon,
                child: Container(
                  width: 46,
                  height: 46,
                  alignment: Alignment.center,
                  decoration: look.box(icon == _icon ? look.main.color : look.tint),
                  child: LineIcon(icon, size: 24, color: icon == _icon ? look.main.text : look.ink),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
