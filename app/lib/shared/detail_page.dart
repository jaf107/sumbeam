import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import 'bottom_bar.dart';
import 'page_frame.dart';
import 'tap_area.dart';

/// A page about one thing: Back, its name, perhaps a large amount, and then its cards.
class DetailPage extends StatelessWidget {
  const DetailPage({
    super.key,
    required this.title,
    this.titleMayWrap = false,
    this.amount,
    this.subtitle,
    this.corner,
    this.children = const [],
  });

  final String title;

  /// For a title that is a whole sentence. A short one shrinks to fit one line.
  final bool titleMayWrap;

  /// Shown large. The title is then a small line above it.
  final String? amount;
  final String? subtitle;

  /// A button beside the title.
  final Widget? corner;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return PageFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(14, pageTop(context) - 12, 20, 2),
            child: Align(alignment: Alignment.centerLeft, child: _BackButton(look)),
          ),
          Expanded(
            child: ListView(
              // A little room at the sides, or the list would cut off the cards' outlines.
              padding: EdgeInsets.fromLTRB(20, 4, 20, pageBottom(context)),
              children: [
                if (amount case final amount?) ...[
                  Semantics(header: true, child: Paragraph(title, color: look.quietInk)),
                  ShrinkToFit(child: Words(amount, size: WordSize.huge, heavy: true)),
                ] else
                  Row(
                    spacing: 12,
                    children: [
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: titleMayWrap
                              ? Text(title, style: wordsStyle(context, WordSize.title, heavy: true))
                              : ShrinkToFit(child: Words(title, size: WordSize.title, heavy: true)),
                        ),
                      ),
                      ?corner,
                    ],
                  ),
                if (subtitle case final subtitle?)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Paragraph(subtitle, color: look.quietInk),
                  ),
                for (final child in children) Padding(padding: const EdgeInsets.only(top: 12), child: child),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton(this.look);

  final Look look;

  @override
  Widget build(BuildContext context) => TapArea(
    onTap: () => Navigator.pop(context),
    label: 'Back',
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          LineIcon(AppIcon.left, size: 22, color: look.ink, thickness: 2),
          const Words('Back', heavy: true),
        ],
      ),
    ),
  );
}
