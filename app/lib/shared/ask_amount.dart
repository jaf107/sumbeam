import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/taka.dart';
import 'tap_area.dart';
import 'typing_page.dart';

/// Asks for one amount, with large number keys. A computer's own number keys work too.
class AskAmount extends StatefulWidget {
  const AskAmount({
    super.key,
    required this.title,
    required this.help,
    this.start,
    this.mayBeZero = false,
    required this.onSave,
  });

  final String title;

  /// The line under the amount. It gets what is typed so far, or null.
  final String Function(int? amount) help;
  final int? start;
  final bool mayBeZero;

  /// Called after this page has closed.
  final ValueChanged<int> onSave;

  @override
  State<AskAmount> createState() => _AskAmountState();
}

class _AskAmountState extends State<AskAmount> {
  static const _longest = 8;

  /// The digits as typed, in whole taka.
  late String _typed = widget.start == null ? '' : digits(widget.start!).replaceAll(',', '');

  int? get _amount => _typed.isEmpty ? null : taka(int.parse(_typed));

  void _add(String key) => setState(() {
    final longer = '$_typed$key'.replaceFirst(RegExp('^0+(?=.)'), '');
    if (longer.length <= _longest) _typed = longer;
  });

  void _erase() => setState(() => _typed = _typed.isEmpty ? '' : _typed.substring(0, _typed.length - 1));

  void _save() {
    final amount = _amount!;
    Navigator.pop(context);
    widget.onSave(amount);
  }

  KeyEventResult _onKeyboard(FocusNode _, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final character = event.character;
    if (character != null && RegExp(r'^\d$').hasMatch(character)) {
      _add(character);
    } else if (event.logicalKey == LogicalKeyboardKey.backspace) {
      _erase();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final amount = _amount;
    final canSave = amount != null && (amount > 0 || widget.mayBeZero);
    return Focus(
      autofocus: true,
      onKeyEvent: _onKeyboard,
      child: TypingPage(
        saveName: 'Save',
        onSave: canSave ? _save : null,
        bottom: _keys(look),
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(header: true, child: Paragraph(widget.title, color: look.quietInk)),
              Semantics(
                liveRegion: true,
                child: ShrinkToFit(child: Words(showTaka(amount ?? 0), size: WordSize.huge, heavy: true)),
              ),
              Paragraph(widget.help(amount), color: look.quietInk),
            ],
          ),
        ],
      ),
    );
  }

  Widget _keys(Look look) => Column(
    spacing: 8,
    children: [
      for (final row in const [
        ['1', '2', '3'],
        ['4', '5', '6'],
        ['7', '8', '9'],
        ['00', '0', 'Erase'],
      ])
        Row(spacing: 8, children: [for (final key in row) Expanded(child: _key(look, key))]),
    ],
  );

  Widget _key(Look look, String key) => TapArea(
    onTap: () => key == 'Erase' ? _erase() : _add(key),
    label: key,
    child: Container(
      height: 56,
      alignment: Alignment.center,
      decoration: look.box(look.tint),
      child: key == 'Erase'
          ? LineIcon(AppIcon.erase, size: 24, color: look.ink)
          : Words(key, size: WordSize.sheet, heavy: true),
    ),
  );
}
