import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import 'bottom_bar.dart';
import 'page_frame.dart';
import 'room.dart';
import 'split_page.dart';
import 'tap_area.dart';

/// A page about one thing: Back, its name, perhaps a large amount, and then its cards.
class DetailPage extends StatelessWidget {
  const DetailPage({
    super.key,
    required this.title,
    this.titleMayWrap = false,
    this.picture,
    this.amount,
    this.subtitle,
    this.corner,
    this.width = 600,
    this.children = const [],
  });

  final String title;

  /// For a title that is a whole sentence. A short one shrinks to fit one line.
  final bool titleMayWrap;

  /// Above the title, such as an account's logo.
  final Widget? picture;

  /// Shown large. The title is then a small line above it.
  final String? amount;
  final String? subtitle;

  /// A button beside the title.
  final Widget? corner;

  /// The widest it gets on a wide screen.
  final double width;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final room = Room.of(context);
    final hasBack = !TopPage.of(context);
    return PageFrame(
      width: room.isWide ? width : 480,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hasBack)
            Padding(
              padding: EdgeInsets.fromLTRB(room.sides - 6, pageTop(context) - 12, 20, 2),
              child: Align(alignment: Alignment.centerLeft, child: _BackButton(look)),
            ),
          Expanded(
            child: ListView(
              // A little room at the sides, or the list would cut off the cards' outlines.
              padding: EdgeInsets.fromLTRB(
                room.sides,
                hasBack ? 4 : pageTop(context) - 12,
                room.sides,
                pageBottom(context),
              ),
              children: [
                if (picture case final picture?)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(padding: const EdgeInsets.only(bottom: 12), child: picture),
                  ),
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
