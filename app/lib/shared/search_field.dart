import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import 'tap_area.dart';
import 'text_box.dart';

class SearchField extends StatelessWidget {
  const SearchField({
    super.key,
    required this.controller,
    required this.label,
    required this.hint,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final quiet = Look.of(context).quietInk;
    return TextBox(
      controller: controller,
      label: label,
      hint: hint,
      onChanged: onChanged,
      isSearch: true,
      before: Padding(
        padding: const EdgeInsets.only(right: 10),
        child: LineIcon(AppIcon.search, size: 20, color: quiet),
      ),
      after: controller.text.isEmpty
          ? null
          : TapArea(
              onTap: () {
                controller.clear();
                onChanged();
              },
              label: 'Empty the search field',
              child: SizedBox.square(
                dimension: 44,
                child: Center(child: LineIcon(AppIcon.close, size: 18, color: quiet, thickness: 2)),
              ),
            ),
    );
  }
}
