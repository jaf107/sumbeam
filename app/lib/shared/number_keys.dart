import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/taka.dart';
import 'tap_area.dart';

/// The digits typed so far, in whole taka.
class TypedAmount {
  const TypedAmount([this._digits = '']);

  factory TypedAmount.from(int? poisha) => TypedAmount(poisha == null ? '' : digits(poisha).replaceAll(',', ''));

  static const _longest = 8;

  final String _digits;

  /// In poisha. Null while nothing is typed.
  int? get amount => _digits.isEmpty ? null : taka(int.parse(_digits));

  TypedAmount plus(String key) {
    final longer = '$_digits$key'.replaceFirst(RegExp('^0+(?=.)'), '');
    return longer.length > _longest ? this : TypedAmount(longer);
  }

  TypedAmount get erased => _digits.isEmpty ? this : TypedAmount(_digits.substring(0, _digits.length - 1));
}

/// Large number keys. A computer's own number keys work too.
class NumberKeyboard extends StatefulWidget {
  const NumberKeyboard({super.key, this.start, required this.onChanged, required this.builder});

  /// The amount shown at first, in poisha.
  final int? start;

  /// Gets the amount in poisha, or null when everything is erased.
  final ValueChanged<int?> onChanged;

  /// Builds the page. It gets the keys, to put where they belong.
  final Widget Function(Widget keys) builder;

  @override
  State<NumberKeyboard> createState() => _NumberKeyboardState();
}

class _NumberKeyboardState extends State<NumberKeyboard> {
  // Kept here, so that two quick taps both count.
  late TypedAmount _typed = TypedAmount.from(widget.start);

  void _change(TypedAmount typed) {
    _typed = typed;
    widget.onChanged(typed.amount);
  }

  KeyEventResult _onComputerKey(FocusNode focus, KeyEvent event) {
    // While someone types words in a box, the digits belong there.
    if (event is KeyUpEvent || !focus.hasPrimaryFocus) return KeyEventResult.ignored;
    final character = event.character;
    if (character != null && RegExp(r'^\d$').hasMatch(character)) {
      _change(_typed.plus(character));
    } else if (event.logicalKey == LogicalKeyboardKey.backspace) {
      _change(_typed.erased);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Focus(
      autofocus: true,
      onKeyEvent: _onComputerKey,
      child: widget.builder(
        Column(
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
        ),
      ),
    );
  }

  Widget _key(Look look, String key) => TapArea(
    onTap: () => _change(key == 'Erase' ? _typed.erased : _typed.plus(key)),
    label: key,
    child: Container(
      height: 52,
      alignment: Alignment.center,
      decoration: look.box(look.tint),
      child: key == 'Erase'
          ? LineIcon(AppIcon.erase, size: 24, color: look.ink)
          : Words(key, size: WordSize.sheet, heavy: true),
    ),
  );
}
