import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../look/look.dart';
import '../look/words.dart';

/// A box to type words in. [before] and [after] sit inside it, such as a search icon.
/// Digits only. iOS 27 crashes when its number pad opens with some other keyboards installed, such as SwiftKey. A signed
/// number gets the usual keyboard with its row of digits instead.
const digitsOnly = TextInputType.numberWithOptions(signed: true);

class TextBox extends StatelessWidget {
  const TextBox({
    super.key,
    required this.controller,
    required this.label,
    required this.hint,
    required this.onChanged,
    this.before,
    this.after,
    this.isSearch = false,
    this.startsOpen = false,
    this.typing,
    this.fillsIn,
    this.formats,
    this.isRight = false,
    this.lines = 1,
    this.onDone,
    this.isSecret = false,
    this.focus,
  });

  /// An iPhone zooms the whole page in when typed text is smaller than this, and doesn't zoom out again.
  static const _size = 16.0;

  /// Holds the text. The screen owns it, so it can read and clear it.
  final TextEditingController controller;
  final String label;
  final String hint;
  final VoidCallback onChanged;
  final Widget? before;
  final Widget? after;
  final bool isSearch;

  /// Opens the keyboard right away.
  final bool startsOpen;

  /// Which keyboard opens, such as the one for numbers.
  final TextInputType? typing;

  /// What the phone may offer to fill in, from [AutofillHints].
  final String? fillsIn;

  /// Changes what is typed while it is typed, such as commas in an amount.
  final List<TextInputFormatter>? formats;

  /// For amounts, which line up on the right. They are written heavier too.
  final bool isRight;

  /// More than one for a whole message.
  final int lines;

  /// After the keyboard's own Done key.
  final VoidCallback? onDone;

  /// Shows dots instead of what is typed, such as for a passcode.
  final bool isSecret;

  /// For a page that puts the cursor here itself.
  final FocusNode? focus;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final style = wordsStyle(context, WordSize.body, heavy: isRight).copyWith(fontSize: _size);
    return Container(
      constraints: const BoxConstraints(minHeight: 46),
      padding: const EdgeInsets.only(left: 14),
      decoration: look.box(look.tint),
      child: Row(
        children: [
          ?before,
          Expanded(
            child: Semantics(
              label: label,
              child: Material(
                type: MaterialType.transparency,
                child: TextField(
                  controller: controller,
                  focusNode: focus,
                  autofocus: startsOpen,
                  keyboardType: typing ?? (lines > 1 ? TextInputType.multiline : null),
                  autofillHints: fillsIn == null ? null : [fillsIn!],
                  inputFormatters: formats,
                  textAlign: isRight ? TextAlign.right : TextAlign.start,
                  minLines: lines,
                  maxLines: lines,
                  onSubmitted: (_) => onDone?.call(),
                  onChanged: (_) => onChanged(),
                  // Names of shops and banks aren't dictionary words.
                  autocorrect: false,
                  obscureText: isSecret,
                  enableSuggestions: !isSecret,
                  textCapitalization: isSearch || typing != null
                      ? TextCapitalization.none
                      : TextCapitalization.sentences,
                  textInputAction: lines > 1
                      ? TextInputAction.newline
                      : isSearch
                      ? TextInputAction.search
                      : TextInputAction.done,
                  onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
                  style: style,
                  cursorColor: look.ink,
                  keyboardAppearance: look.isDark ? Brightness.dark : Brightness.light,
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    hintText: hint,
                    hintStyle: style.copyWith(color: look.quietInk, fontWeight: FontWeight.w500),
                  ),
                ),
              ),
            ),
          ),
          after ?? const SizedBox(width: 14),
        ],
      ),
    );
  }
}
