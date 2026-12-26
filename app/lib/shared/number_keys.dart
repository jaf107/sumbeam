import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/taka.dart';
import 'room.dart';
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
  const NumberKeyboard({super.key, this.start, required this.onChanged, this.onDone, required this.builder});

  /// The amount shown at first, in poisha.
  final int? start;

  /// Gets the amount in poisha, or null when everything is erased.
  final ValueChanged<int?> onChanged;

  /// What Enter does on a computer. Null while there is nothing to save.
  final VoidCallback? onDone;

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

  @override
  Widget build(BuildContext context) {
    void onDigit(String digit) => _change(_typed.plus(digit));
    void onErase() => _change(_typed.erased);
    return ComputerKeys(
      onDigit: onDigit,
      onErase: onErase,
      onDone: widget.onDone,
      child: widget.builder(
        RoomScope.hasNumberKeys(context)
            ? Paragraph('Type the amount on your keyboard.', color: Look.of(context).quietInk)
            : NumberPad(hasDoubleZero: true, onDigit: onDigit, onErase: onErase),
      ),
    );
  }
}

/// Lets a computer's own number keys do the same as the large ones on the screen.
class ComputerKeys extends StatefulWidget {
  const ComputerKeys({super.key, required this.onDigit, required this.onErase, this.onDone, required this.child});

  final ValueChanged<String> onDigit;
  final VoidCallback onErase;

  /// What Enter does, if anything.
  final VoidCallback? onDone;
  final Widget child;

  @override
  State<ComputerKeys> createState() => _ComputerKeysState();
}

class _ComputerKeysState extends State<ComputerKeys> {
  final _focus = FocusNode(debugLabel: 'Number keys');

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_listenAgain);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_listenAgain);
    _focus.dispose();
    super.dispose();
  }

  /// A click beside a text box leaves nothing listening. From then on the digits are for the amount again.
  void _listenAgain() {
    final now = FocusManager.instance.primaryFocus;
    if (now != null && now == _focus.enclosingScope) _focus.requestFocus();
  }

  KeyEventResult _onKey(FocusNode focus, KeyEvent event) {
    // While someone types words in a box, the digits belong there.
    final isInTextBox =
        FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<EditableText>() != null;
    if (event is KeyUpEvent || isInTextBox) return KeyEventResult.ignored;
    final character = event.character;
    if (character != null && RegExp(r'^\d$').hasMatch(character)) {
      widget.onDigit(character);
    } else if (event.logicalKey == LogicalKeyboardKey.backspace) {
      widget.onErase();
    } else if (_isEnter(event) && widget.onDone != null && focus.hasPrimaryFocus) {
      widget.onDone!();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) =>
      Focus(focusNode: _focus, autofocus: true, onKeyEvent: _onKey, child: widget.child);

  /// Not while it is held down, or it would save again and again.
  bool _isEnter(KeyEvent event) =>
      event is KeyDownEvent &&
      (event.logicalKey == LogicalKeyboardKey.enter || event.logicalKey == LogicalKeyboardKey.numpadEnter);
}

/// The large number keys themselves.
class NumberPad extends StatelessWidget {
  const NumberPad({super.key, this.hasDoubleZero = false, required this.onDigit, required this.onErase});

  /// Handy for amounts. A passcode has an empty place there.
  final bool hasDoubleZero;
  final ValueChanged<String> onDigit;
  final VoidCallback onErase;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Column(
      spacing: 8,
      children: [
        for (final row in [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
          [hasDoubleZero ? '00' : '', '0', 'Erase'],
        ])
          Row(
            spacing: 8,
            children: [for (final key in row) Expanded(child: key.isEmpty ? const SizedBox() : _key(look, key))],
          ),
      ],
    );
  }

  Widget _key(Look look, String key) => TapArea(
    onTap: key == 'Erase' ? onErase : () => onDigit(key),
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
