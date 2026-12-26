import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import 'tap_area.dart';

/// The dot that says "this needs an answer". Nothing else uses this colour.
class AlertDot extends StatelessWidget {
  const AlertDot({super.key, this.size = 8});

  final double size;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Container(
      width: size,
      height: size,
      decoration: look.box(look.alert, corner: size / 2, outlineWidth: 1.5),
    );
  }
}

/// A small square that shows which colour stands for what.
class Swatch extends StatelessWidget {
  const Swatch(this.color, {super.key});

  final Color color;

  @override
  Widget build(BuildContext context) =>
      Container(width: 9, height: 9, decoration: Look.of(context).box(color, corner: 3, outlineWidth: 1.5));
}

/// A total in a rounded badge, beside the heading it belongs to.
class Badge extends StatelessWidget {
  const Badge(this.text, this.fill, {super.key});

  final String text;
  final Fill fill;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
    decoration: Look.of(context).box(fill.color, corner: 14, outlineWidth: 1.5),
    child: Words(text, size: WordSize.small, heavy: true, color: fill.text),
  );
}

/// The square button in the top corner, such as Inbox.
class SquareButton extends StatelessWidget {
  const SquareButton({super.key, required this.icon, required this.label, required this.onTap, this.count = 0});

  final AppIcon icon;
  final String label;
  final VoidCallback onTap;

  /// Shown on the corner when above zero.
  final int count;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return TapArea(
      onTap: onTap,
      label: label,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: look.box(look.tint),
            child: LineIcon(icon, size: 22, color: look.ink),
          ),
          if (count > 0)
            Positioned(
              top: -5,
              right: -5,
              child: Container(
                constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: look.box(look.alert, outlineWidth: 1.5),
                child: Words(
                  count > 99 ? '99+' : '$count',
                  size: WordSize.small,
                  heavy: true,
                  color: look.alertText,
                  align: TextAlign.center,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A list with its heading, on a card.
class ListCard extends StatelessWidget {
  const ListCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: look.card,
        borderRadius: BorderRadius.circular(look.corner),
        boxShadow: look.cardShadows,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      ),
    );
  }
}

/// One line of a list: an icon, a name with a quieter line under it, and an amount.
class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    required this.icon,
    required this.name,
    required this.detail,
    required this.amount,
    this.amountColor,
    required this.hasLine,
    required this.onTap,
  });

  final AppIcon icon;
  final String name;
  final String detail;
  final String amount;
  final Color? amountColor;

  /// A thin line above. The first row has none.
  final bool hasLine;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final amountWords = ShrinkToFit(child: Words(amount, heavy: true, color: amountColor));
    final isBelow = hasLargeText(context);
    return TapArea(
      onTap: onTap,
      label: '$name, $detail, $amount',
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: hasLine ? look.line : look.card)),
        ),
        child: Row(
          spacing: 12,
          children: [
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: look.box(look.tint, outlineWidth: 1.5),
              child: LineIcon(icon, size: 20, color: look.ink),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Words(name, heavy: true),
                  Words(detail, size: WordSize.small, color: look.quietInk),
                  if (isBelow) amountWords,
                ],
              ),
            ),
            if (!isBelow) amountWords,
          ],
        ),
      ),
    );
  }
}
