import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/money_store.dart';
import '../money/question.dart';
import '../shared/choice_sheet.dart';
import '../shared/big_button.dart';
import '../shared/detail_page.dart';
import '../shared/open_page.dart';
import '../shared/small_button.dart';
import '../shared/same_height.dart';
import '../shared/small_parts.dart';
import '../shared/split_page.dart';
import '../shared/tap_area.dart';

/// One question on a card of its own: a line of detail, small answers, and the rest behind a tap.
class QuestionCard extends StatelessWidget {
  const QuestionCard({
    super.key,
    required this.title,
    required this.detail,
    this.done,
    this.isOpen = false,
    required this.openLabel,
    required this.onOpen,
    required this.buttons,
    this.onUndo,
  });

  final String title;
  final String detail;

  /// What was decided. It takes the place of [detail], so the cards below don't move.
  final String? done;

  /// Whether what is behind it is open beside the list.
  final bool isOpen;

  /// What a tap on the words does, for screen readers.
  final String openLabel;
  final VoidCallback onOpen;
  final List<Widget> buttons;

  /// Takes the place of [buttons] once it is [done].
  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final done = this.done;
    return ListCard(
      isOpen: isOpen,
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
                        SameHeight(
                          index: done == null ? 0 : 1,
                          children: [
                            SmallText(detail, color: look.quietInk),
                            if (done != null)
                              Row(
                                spacing: 4,
                                children: [
                                  LineIcon(AppIcon.check, size: 16, color: look.ink, thickness: 2.4),
                                  Expanded(child: Semantics(liveRegion: true, child: SmallText(done, heavy: true))),
                                ],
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
        SameHeight(
          index: done == null ? 0 : 1,
          children: [
            Wrap(spacing: 8, children: buttons),
            if (done != null) Wrap(children: [SmallButton('Undo', onTap: onUndo!)]),
          ],
        ),
        const SizedBox(height: 3),
      ],
    );
  }
}

/// Shows the messages behind a question, beside the list if there is room.
void showSeen(BuildContext context, Question question) => Beside.read(context) != null
    ? openPage(context, SeenPage(question.id))
    : showSheet(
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

/// What Sumbeam saw, on the right of a wide screen.
class SeenPage extends StatelessWidget implements AboutOne {
  const SeenPage(this.id, {super.key});

  final String id;

  @override
  Object get one => id;

  @override
  Widget build(BuildContext context) {
    final money = MoneyScope.of(context).now;
    // Questions about bills are worked out, so an open one may be in the second list only.
    final question = money.questions.followedBy(money.openQuestions).where((q) => q.id == id).firstOrNull;
    if (question == null) return const DetailPage(title: 'This question is gone');
    return DetailPage(
      title: question.title,
      titleMayWrap: true,
      subtitle: question.given?.answer.done ?? 'This is what Sumbeam saw.',
      children: [ListCard(children: seenRows(question))],
    );
  }
}

List<Widget> seenRows(Question question) => [
  for (final (i, seen) in question.seen.indexed)
    ListRow(icon: seen.icon, name: seen.name, detail: seen.detail, amount: seen.amount, hasLine: i > 0),
];
