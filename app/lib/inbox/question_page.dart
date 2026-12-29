import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../entries/ask.dart';
import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/days.dart';
import '../money/entry.dart';
import '../money/money_store.dart';
import '../money/question.dart';
import '../money/taka.dart';
import '../shared/account_badge.dart';
import '../shared/detail_page.dart';
import '../shared/open_page.dart';
import '../shared/page_frame.dart';
import '../shared/room.dart';
import '../shared/small_button.dart';
import '../shared/small_parts.dart';
import '../shared/split_page.dart';
import '../shared/tap_area.dart';
import '../why/why_page.dart';
import 'answer_tiles.dart';
import 'give_answer.dart';
import 'inbox_keys.dart';
import 'related_card.dart';
import 'swipe_card.dart';
import 'what_happened.dart';

/// One question at a time: the account, the amount, the question, what may belong to it, and large answers.
///
/// After an answer the next question comes by itself. On a phone the page closes after the last one.
class QuestionPage extends StatefulWidget implements AboutOne {
  const QuestionPage(this.id, {super.key, this.all = const [], this.last});

  final String id;

  /// The questions the Inbox showed, in the same order.
  final List<String> all;

  /// The one just answered, so that it can still be undone.
  final String? last;

  @override
  Object get one => id;

  @override
  State<QuestionPage> createState() => _QuestionPageState();
}

class _QuestionPageState extends State<QuestionPage> {
  late String _id = widget.id;
  late String? _last = widget.last;

  /// Parts of a shared bill that the person took out.
  final _leftOut = <String>{};
  final _card = GlobalKey<SwipeCardState>();

  /// Questions about bills are worked out, so an open one may be in the second list only.
  static Map<String, Question> _byId(BuildContext context) {
    final money = MoneyScope.read(context).now;
    return {for (final question in money.questions.followedBy(money.openQuestions)) question.id: question};
  }

  /// The next one that waits, going round to those that were left for later.
  String? _nextOpen() {
    final byId = _byId(context);
    final at = widget.all.indexOf(_id);
    return [
      ...widget.all.skip(at + 1),
      ...widget.all.take(at < 0 ? 0 : at),
    ].where((id) => byId[id]?.isAnswered == false).firstOrNull;
  }

  void _show(String id, {String? last}) {
    if (SplitPage.isBeside(context)) {
      return SplitPage.openNext(context, QuestionPage(id, all: widget.all, last: last));
    }
    setState(() {
      _id = id;
      _last = last;
      _leftOut.clear();
    });
  }

  void _answer(Question question, Answer answer) {
    final left = [...question.parts.where((part) => _leftOut.contains(part.id))];
    giveAnswer(context, question, answer.without(left), onSaved: _goOn);
  }

  void _goOn() {
    if (!mounted) return;
    final next = _nextOpen();
    if (next != null) return _show(next, last: _id);
    // Beside the list it stays, and says what was answered.
    if (!SplitPage.isBeside(context)) Navigator.pop(context);
  }

  void _later() {
    final next = _nextOpen();
    if (next != null) return _show(next);
    if (!SplitPage.isBeside(context)) Navigator.pop(context);
  }

  void _undo(Question question) {
    takeBack(context, question);
    if (question.id != _id) _show(question.id);
  }

  void _tick(String partId) =>
      setState(() => _leftOut.contains(partId) ? _leftOut.remove(partId) : _leftOut.add(partId));

  @override
  Widget build(BuildContext context) {
    MoneyScope.of(context);
    final byId = _byId(context);
    final question = byId[_id];
    if (question == null) return const DetailPage(title: 'This question is gone');
    final room = Room.of(context);
    final padding = MediaQuery.paddingOf(context);
    final page = PageFrame(
      width: 560,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          room.sides,
          room.isWide ? padding.top + 24 : padding.top + 6,
          room.sides,
          padding.bottom + 8,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _top(question, [for (final id in widget.all) ?byId[id]]),
            Expanded(
              child: LayoutBuilder(
                builder: (context, place) => SingleChildScrollView(
                  // Shadows and outlines of the cards would be cut off without a little room.
                  padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: place.maxHeight - 8),
                    // The answers stand at the bottom, under the thumb, however long the question is.
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(),
                        _swipeable(question),
                        if (!question.isAnswered)
                          AnswerTiles(question, onAnswer: (answer) => _answer(question, answer)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            _bottom(question.isAnswered ? question : byId[_last]),
          ],
        ),
      ),
    );
    if (!RoomScope.hasNumberKeys(context)) return page;
    return CallbackShortcuts(
      bindings: _keys(question, byId[_last]),
      child: Focus(autofocus: true, child: page),
    );
  }

  /// On a computer: 1 to 9 answer, the arrows go from question to question, L is Later, ⌘Z or Ctrl+Z undo, and ?
  /// shows the keys.
  Map<ShortcutActivator, VoidCallback> _keys(Question question, Question? last) {
    final answers = question.isAnswered ? const <Answer>[] : inTileOrder(question);
    final at = widget.all.indexOf(_id);
    final undone = question.isAnswered ? question : last;
    void undo() {
      if (undone?.given != null) _undo(undone!);
    }

    return {
      for (final (i, answer) in answers.take(9).indexed) ...{
        SingleActivator(LogicalKeyboardKey(LogicalKeyboardKey.digit1.keyId + i)): () => _answer(question, answer),
        SingleActivator(LogicalKeyboardKey(LogicalKeyboardKey.numpad1.keyId + i)): () => _answer(question, answer),
      },
      if (at + 1 < widget.all.length)
        const SingleActivator(LogicalKeyboardKey.arrowDown): () => _show(widget.all[at + 1]),
      if (at > 0) const SingleActivator(LogicalKeyboardKey.arrowUp): () => _show(widget.all[at - 1]),
      if (!question.isAnswered) const SingleActivator(LogicalKeyboardKey.keyL): _later,
      const SingleActivator(LogicalKeyboardKey.keyZ, meta: true): undo,
      const SingleActivator(LogicalKeyboardKey.keyZ, control: true): undo,
      const CharacterActivator('?'): () => showInboxKeys(context),
    };
  }

  Widget _top(Question question, List<Question> all) {
    final look = Look.of(context);
    final done = all.where((q) => q.isAnswered).length;
    return Row(
      spacing: 12,
      children: [
        if (!TopPage.of(context)) SquareButton(icon: AppIcon.left, label: 'Back', onTap: () => Navigator.pop(context)),
        Expanded(
          // Very many pieces would be too thin to see, or to tap.
          child: all.length > 20
              ? Semantics(
                  container: true,
                  label: '$done of ${all.length} answered',
                  excludeSemantics: true,
                  child: Words('$done of ${all.length}', heavy: true, color: look.quietInk),
                )
              // A tap opens the question under the finger. One place for the whole row, since a single bar can be
              // narrower than a finger.
              : Semantics(
                  container: true,
                  label: '$done of ${all.length} answered',
                  excludeSemantics: true,
                  child: LayoutBuilder(
                    builder: (context, place) => GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapUp: (tap) {
                        final i = (tap.localPosition.dx / place.maxWidth * all.length).floor();
                        _show(all[i.clamp(0, all.length - 1)].id);
                      },
                      child: SizedBox(
                        height: 44,
                        child: Row(
                          spacing: 4,
                          children: [
                            for (final one in all)
                              Expanded(
                                child: Container(
                                  height: 5,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(3),
                                    color: one.isAnswered
                                        ? look.main.color
                                        : one.id == question.id
                                        ? look.alert
                                        : look.axis,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
        ),
        // It keeps its place after an answer.
        Visibility.maintain(
          visible: !question.isAnswered,
          child: SmallButton('Later', icon: AppIcon.clock, onTap: _later),
        ),
        if (RoomScope.hasNumberKeys(context)) SmallButton('?', label: 'Keys', onTap: () => showInboxKeys(context)),
      ],
    );
  }

  Widget _swipeable(Question question) {
    final [first, ..., last] = question.answers.length < 2
        ? [question.answers.first, question.answers.first]
        : question.answers;
    final canSwipe = !question.isAnswered && question.answers.length == 2;
    return SwipeCard(
      key: _card,
      canSwipe: canSwipe,
      onSwiped: (way) => _answer(question, way == Way.right ? first : last),
      builder: (distance) => Stack(
        children: [
          SizedBox(width: double.infinity, child: _middle(question)),
          if (canSwipe) ...[
            _SwipedAnswer(first, Alignment.topLeft, distance),
            _SwipedAnswer(last, Alignment.topRight, -distance),
          ],
        ],
      ),
    );
  }

  Widget _middle(Question question) {
    final look = Look.of(context);
    final style = wordsStyle(context, WordSize.sheet, heavy: true);
    final cameFrom = _cameFrom(question);
    final isRelated = cameFrom != null && question.related.any((seen) => seen.entryId == cameFrom.id);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        children: [
          if (question.account case final account?) AccountBadge(account, isLarge: true),
          if (question.amount.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: ShrinkToFit(
                alignment: Alignment.center,
                child: Words(_amountOf(question), size: WordSize.huge, heavy: true, color: question.tone.text(look)),
              ),
            )
          else
            const SizedBox(height: 14),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 14,
            runSpacing: 2,
            children: [
              for (final (icon, text) in question.facts)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 5,
                  children: [
                    LineIcon(icon, size: 17, color: look.quietInk),
                    Flexible(child: SmallText(text, color: look.quietInk)),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 14),
          Semantics(
            header: true,
            child: Text(question.title, textAlign: TextAlign.center, style: style, strutStyle: evenLines(style)),
          ),
          if (cameFrom != null && !isRelated)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: ListCard(children: [_message(cameFrom)]),
            ),
          if (question.related.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: RelatedCard(
                question,
                leftOut: _leftOut,
                onTick: (part) => _tick(part.id),
                message: isRelated ? _message(cameFrom) : null,
              ),
            ),
          if (question.seen.isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: 6), child: _history(question, look)),
        ],
      ),
    );
  }

  /// The entry a question is about, when a message says where it came from.
  Entry? _cameFrom(Question question) {
    final ids = {for (final answer in question.answers) ?answer.change?.entryId};
    if (ids.length != 1) return null;
    final entry = MoneyScope.of(context).now.entries.where((e) => e.id == ids.single).firstOrNull;
    return entry == null || entry.messages.isEmpty ? null : entry;
  }

  /// Opens the message itself, or says that its text was deleted after 90 days.
  Widget _message(Entry entry) {
    final isSms = entry.source == EntrySource.sms;
    final count = entry.messages.length;
    return ListRow(
      icon: isSms ? AppIcon.message : AppIcon.mail,
      name: count > 1 ? 'From $count messages' : 'From ${isSms ? 'an SMS' : 'an email'}',
      detail: 'About ${entry.account}, ${entry.day.shortName}',
      amount: 'See it',
      hasLine: false,
      hasArrow: true,
      onTap: () => openPage(context, WhyPage.entry(entry)),
    );
  }

  /// Of a shared bill, only what is still ticked.
  String _amountOf(Question question) => question.parts.isEmpty
      ? question.amount
      : showChange(
          question.parts.where((part) => !_leftOut.contains(part.id)).fold(0, (sum, part) => sum + part.amount),
        );

  Widget _history(Question question, Look look) => TapArea(
    onTap: () => showWhatHappened(context, question),
    label: question.seenName,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            LineIcon(AppIcon.clock, size: 18, color: look.quietInk),
            Flexible(child: Words(question.seenName, heavy: true, color: look.quietInk)),
            LineIcon(AppIcon.down, size: 14, color: look.quietInk, thickness: 2.6),
          ],
        ),
      ),
    ),
  );

  /// What was answered last, always with the same height.
  Widget _bottom(Question? last) {
    final look = Look.of(context);
    final given = last?.given;
    return Container(
      height: 58,
      decoration: given == null
          ? null
          : BoxDecoration(
              border: Border(top: BorderSide(color: look.line)),
            ),
      child: last == null || given == null
          ? null
          : Row(
              spacing: 8,
              children: [
                LineIcon(AppIcon.check, size: 20, color: look.incomeText, thickness: 2.6),
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    // One line, so that it fits the bar's height at any text size.
                    child: Row(
                      spacing: 4,
                      children: [
                        Flexible(child: Words('Last answer:', color: look.quietInk)),
                        Flexible(flex: 3, child: Words(given.answer.done, heavy: true)),
                      ],
                    ),
                  ),
                ),
                if (given.answer.entryId case final entryId?)
                  SquareButton(icon: AppIcon.tag, label: 'Add a label', onTap: () => askLabel(context, [entryId])),
                SmallButton('Undo', onTap: () => _undo(last)),
              ],
            ),
    );
  }
}

/// The answer that letting go would give. It fades in while the card moves.
class _SwipedAnswer extends StatelessWidget {
  const _SwipedAnswer(this.answer, this.corner, this.distance);

  final Answer answer;
  final Alignment corner;
  final double distance;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final fill = answer.tone.strong(look);
    return Positioned.fill(
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: Align(
            alignment: corner,
            child: Opacity(
              opacity: (distance / 90).clamp(0, 1),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: look.box(fill.color),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    LineIcon(answer.icon, size: 22, color: fill.text, thickness: 2.2),
                    Words(answer.name, size: WordSize.heading, heavy: true, color: fill.text),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
