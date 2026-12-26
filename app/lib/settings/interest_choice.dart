import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/taka.dart';
import '../shared/small_parts.dart';
import '../shared/tap_area.dart';
import 'settings.dart';

/// Two choices, and under them an example that shows where interest goes with each.
class InterestChoice extends StatelessWidget {
  const InterestChoice({super.key, required this.chosen, required this.onChoose});

  final InterestIs? chosen;
  final ValueChanged<InterestIs> onChoose;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final (away, income) = (chosen == InterestIs.givenAway, chosen == InterestIs.income);
    final quiet = Fill(look.tint, look.quietInk);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        _sideBySide(context, [
          _choice(context, InterestIs.givenAway, 'Halal', 'Keeps interest apart'),
          _choice(context, InterestIs.income, 'Regular', 'Counts it as income'),
        ]),
        ListCard(
          children: [
            const SizedBox(height: 8),
            Text('Say your bank adds ৳300 interest', style: wordsStyle(context, WordSize.heading, heavy: true)),
            const SizedBox(height: 4),
            Semantics(
              liveRegion: true,
              child: Paragraph(switch (chosen) {
                InterestIs.givenAway => 'It waits here until you give it away.',
                InterestIs.income => 'It counts like any other income.',
                null => 'Tap one to see where it goes.',
              }, color: look.quietInk),
            ),
            const SizedBox(height: 12),
            _sideBySide(context, [
              _place(context, 'To give away', away ? 300 : 0, away ? Fill(look.alert, look.alertText) : quiet),
              _place(context, 'Your income', income ? 300 : 0, income ? look.income[0] : quiet),
            ]),
            const SizedBox(height: 10),
          ],
        ),
      ],
    );
  }

  /// Below each other when the text is large.
  Widget _sideBySide(BuildContext context, List<Widget> two) => hasLargeText(context)
      ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: two)
      : IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [for (final one in two) Expanded(child: one)],
          ),
        );

  Widget _choice(BuildContext context, InterestIs choice, String name, String detail) {
    final look = Look.of(context);
    final isChosen = choice == chosen;
    return TapArea(
      onTap: () => onChoose(choice),
      label: '$name. $detail',
      isChosen: isChosen,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: look.box(look.tint).copyWith(border: isChosen ? Border.all(color: look.ink, width: 2.5) : null),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Row(
              children: [
                Expanded(child: Words(name, size: WordSize.heading, heavy: true)),
                if (isChosen) LineIcon(AppIcon.check, size: 22, color: look.ink, thickness: 2.6),
              ],
            ),
            Paragraph(detail, color: look.quietInk),
          ],
        ),
      ),
    );
  }

  Widget _place(BuildContext context, String name, int amount, Fill fill) => Container(
    constraints: const BoxConstraints(minHeight: 76),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: Look.of(context).box(fill.color),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Words(name, size: WordSize.small, heavy: true, color: fill.text),
        Words(showTaka(taka(amount)), size: WordSize.heading, heavy: true, color: fill.text),
      ],
    ),
  );
}
