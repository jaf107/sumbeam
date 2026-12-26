import 'package:material_ui/material_ui.dart';

import '../look/look.dart';
import '../look/words.dart';

/// A box to type words in. [before] and [after] sit inside it, such as a search icon.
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
  });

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

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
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
                  autofocus: startsOpen,
                  onChanged: (_) => onChanged(),
                  // Names of shops and banks aren't dictionary words.
                  autocorrect: false,
                  textCapitalization: isSearch ? TextCapitalization.none : TextCapitalization.sentences,
                  textInputAction: isSearch ? TextInputAction.search : TextInputAction.done,
                  onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
                  style: wordsStyle(context, WordSize.body),
                  cursorColor: look.ink,
                  keyboardAppearance: look.isDark ? Brightness.dark : Brightness.light,
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    hintText: hint,
                    hintStyle: wordsStyle(context, WordSize.body, color: look.quietInk),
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
