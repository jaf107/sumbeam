import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import 'above_buttons.dart';
import 'big_button.dart';
import 'bottom_bar.dart';
import 'page_frame.dart';
import 'small_window.dart';
import 'tap_area.dart';

/// A page for typing one thing in: a cross at the top, the main button under what is typed, no tabs.
class TypingPage extends StatelessWidget {
  const TypingPage({
    super.key,
    required this.children,
    this.bottom,
    this.below,
    required this.saveName,
    required this.onSave,
    this.onBack,
  });

  final List<Widget> children;

  /// Stays just above the button, such as the number keys.
  final Widget? bottom;

  /// Under the button, such as "I'm not sure".
  final Widget? below;
  final String saveName;

  /// Null while there is nothing to save yet.
  final VoidCallback? onSave;

  /// Shows a back arrow in place of the cross, for a second page.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    // The keyboard covers the bottom of the page, so the button moves up above it.
    // A small window has moved up already.
    final isWindow = InWindow.of(context);
    final keyboard = isWindow ? 0.0 : MediaQuery.viewInsetsOf(context).bottom;
    return PageFrame(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          pageTop(context) - 12,
          20,
          keyboard > 0 ? keyboard + 12 : MediaQuery.paddingOf(context).bottom + 20,
        ),
        child: Column(
          mainAxisSize: isWindow ? MainAxisSize.min : MainAxisSize.max,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: TapArea(
                onTap: onBack ?? () => Navigator.pop(context),
                label: onBack == null ? 'Close' : 'Back',
                child: SizedBox.square(
                  dimension: 44,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: LineIcon(
                      onBack == null ? AppIcon.close : AppIcon.back,
                      size: 22,
                      color: look.ink,
                      thickness: 2,
                    ),
                  ),
                ),
              ),
            ),
            Flexible(
              fit: isWindow ? FlexFit.loose : FlexFit.tight,
              child: AboveButtons(
                hasNumberKeys: bottom != null,
                content: SingleChildScrollView(
                  // Keeps the last field off the keys, which follow it at once in a wide window.
                  padding: EdgeInsets.only(bottom: AboveButtons.isWide(context) && bottom != null ? 16 : 0),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: children),
                ),
                buttons: [
                  ?bottom,
                  const SizedBox(height: 12),
                  BigButton(saveName, onTap: onSave),
                  ?below,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
