import 'package:flutter/widgets.dart';

import '../entries/entry_page.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/money_store.dart';
import '../money/question.dart';
import '../shared/account_badge.dart';
import '../shared/choice_sheet.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';
import '../shared/tap_area.dart';

/// Shows what happened around a question, oldest first. A tap on a payment opens it.
void showWhatHappened(BuildContext context, Question question) => showSheet(
  context,
  title: question.seenName,
  content: (sheet) {
    final known = {for (final entry in MoneyScope.of(sheet).now.entries) entry.id};
    VoidCallback? open(Seen seen) => !known.contains(seen.entryId)
        ? null
        : () {
            Navigator.pop(sheet);
            openPage(context, EntryPage(seen.entryId!));
          };
    // More than three don't fit beside each other.
    final isRow = question.seen.length <= 3 && !hasLargeText(sheet);
    return ListCard(
      children: [
        if (isRow)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, seen) in question.seen.indexed)
                  Expanded(
                    child: _Step(seen, hasLine: i > 0, onTap: open(seen)),
                  ),
              ],
            ),
          )
        else
          ...seenRows(context, question.seen, onTap: open),
      ],
    );
  },
);

/// The same things below each other.
List<Widget> seenRows(BuildContext context, List<Seen> all, {VoidCallback? Function(Seen seen)? onTap}) {
  final look = Look.of(context);
  return [
    for (final (i, seen) in all.indexed)
      ListRow(
        picture: RoundIcon(seen.icon, _fillOf(seen, look), size: 38),
        name: seen.name,
        detail: seen.detail,
        amount: seen.amount,
        hasLine: i > 0,
        onTap: onTap?.call(seen),
      ),
  ];
}

/// The one without a message has the colour of something that needs an answer.
Fill _fillOf(Seen seen, Look look) => seen.isGap ? Fill(look.alert, look.alertText) : seen.tone.soft(look);

class _Step extends StatelessWidget {
  const _Step(this.seen, {required this.hasLine, required this.onTap});

  static const _size = 56.0;

  final Seen seen;

  /// To the one before.
  final bool hasLine;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final label = [seen.name, seen.amount, seen.detail].where((part) => part.isNotEmpty).join(', ');
    final step = LayoutBuilder(
      builder: (context, place) => Stack(
        clipBehavior: Clip.none,
        children: [
          if (hasLine)
            Positioned(
              left: _size / 2 + 6 - place.maxWidth / 2,
              top: _size / 2 - 1,
              width: place.maxWidth - _size - 12,
              height: 2,
              child: ColoredBox(color: look.axis),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Column(
              children: [
                Center(child: RoundIcon(seen.icon, _fillOf(seen, look), size: _size)),
                const SizedBox(height: 10),
                ShrinkToFit(alignment: Alignment.center, child: Words(seen.amount, heavy: true)),
                Words(seen.name, size: WordSize.small, color: look.quietInk),
                Text(
                  seen.detail,
                  textAlign: TextAlign.center,
                  style: wordsStyle(context, WordSize.small, color: look.quietInk),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return onTap == null
        ? Semantics(container: true, label: label, excludeSemantics: true, child: step)
        : TapArea(onTap: onTap!, label: label, child: step);
  }
}
