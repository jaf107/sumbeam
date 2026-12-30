import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/account.dart';
import '../money/card_limit.dart';
import '../money/taka.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';
import 'card_limit_page.dart';

/// How much of a card's limit is used and what is left (CC21). Left is never green: it is the bank's money.
class LimitCard extends StatelessWidget {
  const LimitCard(this.card, {super.key});

  final Account card;

  @override
  Widget build(BuildContext context) {
    final limit = card.limit;
    void open() => openFullPage(context, CardLimitPage(card.name));
    final taka = limit.takaLeftOr(card.amount ?? 0);
    final hasParts = limit.hasParts;
    return ListCard(
      children: [
        const CardHeading('Limit'),
        if (limit.taka == null && (!hasParts || limit.dollar == null))
          _Add('Add the limit', onTap: open)
        else ...[
          if (taka == null)
            _Add('Add the taka limit', onTap: open)
          else
            _Part(left: taka, of: limit.taka!, show: showTaka, canHaveExtra: hasParts),
          if (hasParts)
            if (limit.dollarLeftOr case final dollar?)
              _Part(left: dollar, of: limit.dollar!, show: showDollars, canHaveExtra: true)
            else
              _Add('Add the dollar limit', onTap: open),
        ],
      ],
    );
  }
}

/// A bar filled as far as the part is used, and "৳3,80,000 left … of ৳5,00,000" under it.
class _Part extends StatelessWidget {
  const _Part({required this.left, required this.of, required this.show, required this.canHaveExtra});

  final int left;
  final int of;
  final String Function(int minor) show;

  /// Each part of a card with two shows its own extra. A card with one limit says so in its title instead.
  final bool canHaveExtra;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final shown = canHaveExtra || left <= of ? left : of;
    final (words, color) = shown < 0
        ? ('${show(-shown)} over', look.spendingText)
        : shown > of
        ? ('${show(shown - of)} extra', look.ink)
        : ('${show(shown)} left', look.ink);
    final used = ((of - shown) / of).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 10,
            margin: const EdgeInsets.symmetric(vertical: 8),
            alignment: Alignment.centerLeft,
            decoration: look.box(look.tint, corner: 5),
            child: FractionallySizedBox(
              widthFactor: used,
              heightFactor: 1,
              child: DecoratedBox(decoration: look.box(look.spending[2].color, corner: 5)),
            ),
          ),
          Row(
            children: [
              Expanded(child: Words(words, heavy: true, color: color)),
              Words('of ${show(of)}', size: WordSize.small, color: look.quietInk),
            ],
          ),
        ],
      ),
    );
  }
}

/// A part with no limit typed yet. The limit is optional, so this isn't in the "needs you" colour.
class _Add extends StatelessWidget {
  const _Add(this.name, {required this.onTap});

  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) =>
      ListRow(icon: AppIcon.plus, name: name, hasLine: false, hasArrow: true, onTap: onTap);
}
