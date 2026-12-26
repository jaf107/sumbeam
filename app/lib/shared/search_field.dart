import 'package:material_ui/material_ui.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import 'tap_area.dart';

class SearchField extends StatelessWidget {
  const SearchField({
    super.key,
    required this.controller,
    required this.label,
    required this.hint,
    required this.onChanged,
  });

  /// Holds the text. The screen owns it, so it can read and clear it.
  final TextEditingController controller;
  final String label;
  final String hint;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 46),
      padding: const EdgeInsets.only(left: 14),
      decoration: look.box(look.tint),
      child: Row(
        children: [
          LineIcon(AppIcon.search, size: 20, color: look.quietInk),
          const SizedBox(width: 10),
          Expanded(
            child: Semantics(
              label: label,
              child: Material(
                type: MaterialType.transparency,
                child: TextField(
                  controller: controller,
                  onChanged: (_) => onChanged(),
                  // Shop names aren't dictionary words.
                  autocorrect: false,
                  textInputAction: TextInputAction.search,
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
          if (controller.text.isEmpty)
            const SizedBox(width: 14)
          else
            TapArea(
              onTap: () {
                controller.clear();
                onChanged();
              },
              label: 'Empty the search field',
              child: SizedBox.square(
                dimension: 44,
                child: Center(child: LineIcon(AppIcon.close, size: 18, color: look.quietInk, thickness: 2)),
              ),
            ),
        ],
      ),
    );
  }
}
