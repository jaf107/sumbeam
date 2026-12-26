import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/question.dart';
import '../shared/choice_sheet.dart';
import '../shared/big_button.dart';
import '../shared/small_parts.dart';
import '../shared/tap_area.dart';

/// One question on a card of its own: a line of detail, small answers, and the rest behind a tap.
class QuestionCard extends StatelessWidget {
  const QuestionCard({
    super.key,
    required this.title,
    required this.detail,
    this.done,
    required this.openLabel,
    required this.onOpen,
    required this.buttons,
  });

  final String title;
  final String detail;

  /// What was decided. It takes the place of [detail], so the cards below don't move.
  final String? done;

  /// What a tap on the words does, for screen readers.
  final String openLabel;
  final VoidCallback onOpen;
  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final done = this.done;
    return ListCard(
      children: [
        TapArea(
          onTap: onOpen,
          label: '$title. ${done ?? detail}. $openLabel',
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 54),
            child: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        Text(title, style: wordsStyle(context, WordSize.body, heavy: true)),
                        if (done == null)
                          Text(detail, style: wordsStyle(context, WordSize.small, color: look.quietInk))
                        else
                          Row(
                            spacing: 4,
                            children: [
                              LineIcon(AppIcon.check, size: 16, color: look.ink, thickness: 2.4),
                              Expanded(
                                child: Semantics(
                                  liveRegion: true,
                                  child: Text(done, style: wordsStyle(context, WordSize.small, heavy: true)),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                  LineIcon(AppIcon.right, size: 16, color: look.ink, thickness: 2),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 5),
        Wrap(spacing: 8, children: buttons),
        const SizedBox(height: 3),
      ],
    );
  }
}

/// Shows the messages behind a question.
void showSeen(BuildContext context, Question question) => showSheet(
  context,
  title: question.title,
  text: 'This is what Sumbeam saw.',
  content: (sheet) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ...seenRows(question),
      const SizedBox(height: 14),
      BigButton('Close', isMain: false, onTap: () => Navigator.pop(sheet)),
    ],
  ),
);

List<Widget> seenRows(Question question) => [
  for (final (i, seen) in question.seen.indexed)
    ListRow(icon: seen.icon, name: seen.name, detail: seen.detail, amount: seen.amount, hasLine: i > 0),
];
