import 'package:flutter/widgets.dart';

import '../look/look.dart';
import '../look/words.dart';
import '../money/money_store.dart';
import '../money/question.dart';
import '../shared/big_button.dart';
import '../shared/detail_page.dart';
import '../shared/same_height.dart';
import '../shared/small_button.dart';
import 'give_answer.dart';
import 'question_card.dart';
import 'swipe_card.dart';

/// The same questions as the Inbox, one at a time.
class SwipePage extends StatefulWidget {
  const SwipePage(this.ids, {super.key});

  /// The questions the Inbox showed, in the same order.
  final List<String> ids;

  @override
  State<SwipePage> createState() => _SwipePageState();
}

class _SwipePageState extends State<SwipePage> {
  final _skipped = <String>{};

  /// Reaches into the card on top, so that a button can make it fly.
  final _cards = <String, GlobalKey<SwipeCardState>>{};
  GlobalKey<SwipeCardState> _cardOf(Question question) => _cards.putIfAbsent(question.id, GlobalKey.new);

  void _answer(Question question, Answer answer) {
    // These ask something first, so the card stays until that is done.
    if (answer.needs != Needs.nothing) return giveAnswer(context, question, answer);
    final way = answer == question.answers.last ? Way.left : Way.right;
    _chosen = answer;
    _cardOf(question).currentState!.flyOff(way);
  }

  /// The answer whose button was tapped. A swipe has none, and there the side decides.
  Answer? _chosen;

  void _onSwiped(Question question, Way way) {
    final answer = _chosen ?? (way == Way.right ? question.answers.first : question.answers.last);
    _chosen = null;
    if (way == Way.up) {
      setState(() => _skipped.add(question.id));
    } else {
      giveAnswer(context, question, answer);
    }
  }

  @override
  Widget build(BuildContext context) {
    final money = MoneyScope.of(context).now;
    final byId = {for (final question in money.questions.followedBy(money.openQuestions)) question.id: question};
    final all = [for (final id in widget.ids) ?byId[id]];
    bool isWaiting(Question q) => !q.isAnswered && !_skipped.contains(q.id);
    final at = all.indexWhere(isWaiting);
    final now = at < 0 ? null : all[at];
    final last = at < 0 ? all.lastOrNull : (at == 0 ? null : all[at - 1]);

    if (now == null) return _end(all, last);
    final canSwipe = now.answers.length == 2 && now.answers.every((a) => a.needs != Needs.amount);
    return DetailPage(
      title: '${at + 1} of ${all.length}',
      subtitle: canSwipe ? 'Swipe the card, or tap an answer.' : 'Tap an answer for this one.',
      otherHeadings: const [('', 'Swipe the card, or tap an answer.')],
      children: [
        Stack(
          children: [
            if (at + 1 < all.length) const _CardBehind(),
            // Room for the longest question, so the answers stay under the thumb from card to card.
            Visibility(
              visible: false,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SameHeight(index: 0, children: [for (final question in all) _Card(question, distance: 0)]),
              ),
            ),
            Positioned.fill(
              bottom: 10,
              child: SwipeCard(
                key: _cardOf(now),
                canSwipe: canSwipe,
                onSwiped: (way) => _onSwiped(now, way),
                builder: (distance) => _Card(now, distance: canSwipe ? distance : 0),
              ),
            ),
          ],
        ),
        _answers(now),
        Row(
          spacing: 10,
          children: [
            if (last != null) ...[
              SmallButton('Undo', onTap: () => _undo(last)),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    last.given?.answer.done ?? 'Left in your Inbox',
                    style: wordsStyle(context, WordSize.small, color: Look.of(context).quietInk),
                  ),
                ),
              ),
            ] else
              const Spacer(),
            SmallButton('Not sure', onTap: () => _cardOf(now).currentState!.flyOff(Way.up)),
          ],
        ),
      ],
    );
  }

  void _undo(Question question) =>
      question.isAnswered ? takeBack(context, question) : setState(() => _skipped.remove(question.id));

  /// With two answers, the one for a swipe to the left stands on the left.
  Widget _answers(Question question) {
    final isPair = question.answers.length == 2;
    final buttons = [
      for (final answer in isPair ? question.answers.reversed : question.answers)
        BigButton(
          answer.name,
          isMain: question.isLikely && answer == question.answers.first,
          onTap: () => _answer(question, answer),
        ),
    ];
    if (isPair) return ButtonPair(buttons.first, buttons.last);
    return hasLargeText(context)
        ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: buttons)
        : Row(spacing: 8, children: [for (final button in buttons) Expanded(child: button)]);
  }

  Widget _end(List<Question> all, Question? last) {
    final left = all.where((q) => !q.isAnswered).length;
    return DetailPage(
      title: left == 0 ? 'All done' : 'That’s all for now',
      subtitle: switch (left) {
        0 => 'Your totals are up to date.',
        1 => '1 question is still in your Inbox.',
        _ => '$left questions are still in your Inbox.',
      },
      children: [
        BigButton('Back to Inbox', onTap: () => Navigator.pop(context)),
        if (last != null) BigButton('Undo the last one', isMain: false, onTap: () => _undo(last)),
      ],
    );
  }
}

BoxDecoration _cardLook(Look look) =>
    BoxDecoration(color: look.card, borderRadius: BorderRadius.circular(look.corner), boxShadow: look.cardShadows);

/// The edge of the next card, which shows that there is more.
class _CardBehind extends StatelessWidget {
  const _CardBehind();

  @override
  Widget build(BuildContext context) => Positioned(
    left: 14,
    right: 14,
    bottom: 0,
    height: 80,
    child: DecoratedBox(decoration: _cardLook(Look.of(context))),
  );
}

class _Card extends StatelessWidget {
  const _Card(this.question, {required this.distance});

  final Question question;
  final double distance;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 390),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
      decoration: _cardLook(look),
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(question.title, style: wordsStyle(context, WordSize.title, heavy: true)),
              const SizedBox(height: 6),
              Paragraph(question.detail, color: look.quietInk),
              const SizedBox(height: 14),
              ...seenRows(question),
              const SizedBox(height: 60),
            ],
          ),
          _word(look, question.answers.first.name, Alignment.bottomLeft, distance),
          _word(look, question.answers.last.name, Alignment.bottomRight, -distance),
        ],
      ),
    );
  }

  /// The answer that letting go would give. It fades in while the card moves.
  Widget _word(Look look, String answer, Alignment corner, double distance) => Positioned.fill(
    child: IgnorePointer(
      child: ExcludeSemantics(
        child: Align(
          alignment: corner,
          child: Opacity(
            opacity: (distance / 90).clamp(0, 1),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              decoration: look.box(look.main.color),
              child: Words(answer, size: WordSize.heading, heavy: true, color: look.main.text),
            ),
          ),
        ),
      ),
    ),
  );
}
