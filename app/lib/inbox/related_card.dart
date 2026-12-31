import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/days.dart';
import '../money/entry.dart';
import '../money/question.dart';
import '../money/taka.dart';
import '../shared/small_parts.dart';
import '../shared/tap_area.dart';
import 'what_happened.dart';

/// Payments that may belong to the question, and why they were picked. Each person's part of a shared bill can be left
/// out.
class RelatedCard extends StatelessWidget {
  const RelatedCard(this.question, {super.key, required this.leftOut, required this.onTick, this.message});

  final Question question;

  /// Ids of the parts the person took out.
  final Set<String> leftOut;
  final ValueChanged<Entry> onTick;

  /// The message about the payment above it, so that it is clear which one it belongs to.
  final Widget? message;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return ListCard(
      children: [
        if (question.relatedName.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              spacing: 6,
              children: [
                LineIcon(AppIcon.link, size: 17, color: look.quietInk),
                Expanded(
                  child: Words(question.relatedName, size: WordSize.small, heavy: true, color: look.quietInk),
                ),
                Badge(question.why, Fill(look.tint, look.ink)),
              ],
            ),
          ),
        ...seenRows(context, question.related),
        if (question.parts.isNotEmpty) ...[_bar(look), for (final part in question.parts) _part(context, part)],
        ?message,
      ],
    );
  }

  /// How much of the bill came back, one piece for each person.
  Widget _bar(Look look) {
    final paid = question.parts.where((part) => !leftOut.contains(part.id)).fold(0, (sum, part) => sum + part.amount);
    final own = question.partsOf - paid;
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 4),
      child: Column(
        spacing: 5,
        children: [
          SizedBox(
            height: 10,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 3,
              children: [
                for (final part in question.parts)
                  _piece(part.amount, leftOut.contains(part.id) ? look.line : look.moved.color, look),
                if (question.partsOf > question.parts.fold(0, (sum, part) => sum + part.amount))
                  _piece(question.partsOf - question.parts.fold(0, (sum, p) => sum + p.amount), look.line, look),
              ],
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Words('${showTaka(paid)} back', size: WordSize.small, heavy: true, color: look.movedText),
              ),
              Words('${showTaka(own)} yours', size: WordSize.small, heavy: true),
            ],
          ),
        ],
      ),
    );
  }

  Widget _piece(int amount, Color color, Look look) => Expanded(
    flex: amount,
    child: DecoratedBox(decoration: look.box(color, corner: 5, outlineWidth: 1)),
  );

  Widget _part(BuildContext context, Entry part) {
    final look = Look.of(context);
    final isIn = !leftOut.contains(part.id);
    return TapArea(
      onTap: () => onTick(part),
      label: '${part.name}, ${part.day.shortName}, ${showTaka(part.amount)}',
      isOn: isIn,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Row(
          spacing: 10,
          children: [
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isIn ? look.moved.color : null,
                border: Border.all(color: isIn ? look.moved.color : look.axis, width: 2),
              ),
              child: isIn ? LineIcon(AppIcon.check, size: 14, color: look.moved.text, thickness: 3) : null,
            ),
            Expanded(child: Words(part.name, heavy: true)),
            Words(part.day.shortName, size: WordSize.small, color: look.quietInk),
            Words(showTaka(part.amount), heavy: true),
          ],
        ),
      ),
    );
  }
}
