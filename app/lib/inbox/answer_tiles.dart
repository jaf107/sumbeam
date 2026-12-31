import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/tone.dart';
import '../look/words.dart';
import '../money/question.dart';
import '../shared/account_badge.dart';
import '../shared/room.dart';
import '../shared/tap_area.dart';

/// The answers in the order the tiles show them: each group together, in the order the groups first come.
/// Keys 1 to 9 follow the same order.
List<Answer> inTileOrder(Question question) {
  final groups = <String, List<Answer>>{};
  for (final answer in question.answers) {
    groups.putIfAbsent(answer.group, () => []).add(answer);
  }
  return [for (final answers in groups.values) ...answers];
}

/// The answers as large buttons, three in a row. Those of one group, such as "Moved", stand under its name.
class AnswerTiles extends StatelessWidget {
  const AnswerTiles(this.question, {super.key, required this.onAnswer});

  final Question question;
  final ValueChanged<Answer> onAnswer;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final ordered = inTileOrder(question);
    final groups = <String, List<Answer>>{};
    for (final answer in ordered) {
      groups.putIfAbsent(answer.group, () => []).add(answer);
    }
    final isLarge = hasLargeText(context);
    // On a computer each tile shows the key that gives it. It is always there, so nothing moves.
    final hasKeys = RoomScope.hasNumberKeys(context);
    int? key(Answer answer) {
      final place = ordered.indexOf(answer) + 1;
      return hasKeys && place <= 9 ? place : null;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        for (final MapEntry(key: group, value: answers) in groups.entries) ...[
          if (group.isNotEmpty) _heading(look, group, answers.first.tone),
          if (isLarge)
            for (final answer in answers)
              _AnswerTile(answer, isWide: true, keyNumber: key(answer), onTap: () => onAnswer(answer))
          else
            for (var i = 0; i < answers.length; i += 3)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [
                    for (final answer in answers.skip(i).take(3))
                      Expanded(
                        child: _AnswerTile(
                          answer,
                          isLow: question.answers.length > 3,
                          keyNumber: key(answer),
                          onTap: () => onAnswer(answer),
                        ),
                      ),
                  ],
                ),
              ),
        ],
      ],
    );
  }

  Widget _heading(Look look, String group, Tone tone) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Row(
      spacing: 5,
      children: [
        LineIcon(
          switch (tone) {
            Tone.spending => AppIcon.rises,
            Tone.income => AppIcon.falls,
            _ => AppIcon.swap,
          },
          size: 17,
          color: tone.text(look),
          thickness: 2.4,
        ),
        Flexible(child: Words(group, heavy: true, color: tone.text(look))),
      ],
    ),
  );
}

class _AnswerTile extends StatelessWidget {
  const _AnswerTile(this.answer, {this.isLow = false, this.isWide = false, this.keyNumber, required this.onTap});

  final Answer answer;

  /// With two rows of them there is less height for each.
  final bool isLow;

  /// Below each other, for large text.
  final bool isWide;

  /// The key that gives this answer, on a computer.
  final int? keyNumber;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final fill = answer.tone.soft(look);
    final icon = RoundIcon(answer.icon, answer.tone.strong(look), size: isLow ? 40 : 46);
    final said = answer.result.isNotEmpty ? answer.result : (answer.effect?.name ?? '');
    final effect = switch (answer.effect) {
      final effect? => Text.rich(
        TextSpan(
          children: [
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Padding(
                padding: const EdgeInsets.only(right: 3),
                child: LineIcon(effect.icon, size: 14, color: look.ink, thickness: 2.4),
              ),
            ),
            TextSpan(text: said),
          ],
        ),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        textAlign: isWide ? TextAlign.start : TextAlign.center,
        style: wordsStyle(context, WordSize.small),
      ),
      null => null,
    };
    return TapArea(
      onTap: onTap,
      label: [answer.name, answer.group, said].where((part) => part.isNotEmpty).join(', '),
      child: Stack(
        // The tile keeps the size its row gives it.
        fit: StackFit.passthrough,
        children: [
          Container(
            constraints: BoxConstraints(minHeight: isWide ? 62 : (isLow ? 92 : 116)),
            padding: EdgeInsets.symmetric(horizontal: isWide ? 14 : 4, vertical: 8),
            decoration: look.box(fill.color),
            child: isWide
                ? Row(
                    spacing: 14,
                    children: [
                      icon,
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(answer.name, style: wordsStyle(context, WordSize.body, heavy: true, color: fill.text)),
                            ?effect,
                          ],
                        ),
                      ),
                    ],
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: 6,
                    children: [
                      icon,
                      Text(
                        answer.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: wordsStyle(context, WordSize.body, heavy: true, color: fill.text),
                      ),
                      ?effect,
                    ],
                  ),
          ),
          if (keyNumber case final number?)
            Positioned(
              top: 5,
              // A tile in a row of its own has its icon on the left.
              left: isWide ? null : 8,
              right: isWide ? 10 : null,
              child: ExcludeSemantics(
                child: Words('$number', size: WordSize.small, color: look.quietInk),
              ),
            ),
        ],
      ),
    );
  }
}
