import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import 'account_icon.dart';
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
          if (count > 0) Positioned(top: -5, right: -5, child: CountBadge(count)),
        ],
      ),
    );
  }
}

/// How many things wait for an answer.
class CountBadge extends StatelessWidget {
  const CountBadge(this.count, {super.key});

  final int count;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Container(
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
    );
  }
}

/// A list with its heading, on a card.
class ListCard extends StatelessWidget {
  const ListCard({super.key, this.isOpen = false, required this.children});

  /// Whether what is behind the whole card is open beside the list.
  final bool isOpen;

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isOpen ? Color.alphaBlend(look.openRow, look.card) : look.card,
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

/// The first line of a card: what it holds and, if that adds up to something, how much.
class CardHeading extends StatelessWidget {
  const CardHeading(this.name, {super.key, this.badges = const []});

  final String name;
  final List<Widget> badges;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 6),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 6,
      children: [
        Semantics(header: true, child: Words(name, size: WordSize.heading, heavy: true)),
        if (badges.isNotEmpty) Wrap(spacing: 6, runSpacing: 6, children: badges),
      ],
    ),
  );
}

/// One line of a list: an icon, a name with a quieter line under it, and an amount.
class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    this.icon,
    this.iconFill,
    this.picture,
    required this.name,
    this.detail = '',
    this.needsAnswer = false,
    this.amount = '',
    this.amountColor,
    this.hasLine = true,
    this.hasArrow = false,
    this.isOpen = false,
    this.isDestructive = false,
    this.onTap,
  }) : assert(icon != null || picture != null);

  final AppIcon? icon;

  /// A shade that matches a [ShareBar] above the rows.
  final Fill? iconFill;

  /// Stands in the place of [icon], such as an account's logo.
  final Widget? picture;
  final String name;
  final String detail;

  /// Puts the dot before the detail.
  final bool needsAnswer;
  final String amount;
  final Color? amountColor;

  /// A thin line above. The first row has none.
  final bool hasLine;
  final bool hasArrow;

  /// Whether its page is open beside the list.
  final bool isOpen;

  /// Ends or removes something, such as Sign out. Its icon and name are in the money-out colour.
  final bool isDestructive;

  /// Null for a row that only tells something.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final isBelow = hasLargeText(context);
    final amountWords = amount.isEmpty
        ? const SizedBox()
        : ShrinkToFit(child: Words(amount, heavy: true, color: amountColor));
    final row = Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: hasLine ? look.line : look.card)),
      ),
      child: Row(
        spacing: 12,
        children: [
          picture ?? IconTile(icon!, fill: isDestructive ? Fill(look.tint, look.spendingText) : iconFill),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Words(name, heavy: true, color: isDestructive ? look.spendingText : null),
                if (detail.isNotEmpty)
                  Row(
                    spacing: 6,
                    children: [
                      if (needsAnswer) const AlertDot(),
                      Expanded(child: SmallText(detail, color: look.quietInk)),
                    ],
                  ),
                if (isBelow) amountWords,
              ],
            ),
          ),
          if (!isBelow) amountWords,
          if (hasArrow) LineIcon(AppIcon.right, size: 18, color: look.ink, thickness: 2),
        ],
      ),
    );
    final shown = isOpen ? CustomPaint(painter: _OpenRowPainter(look), child: row) : row;
    final label = [name, detail, amount].where((part) => part.isNotEmpty).join(', ');
    final onTap = this.onTap;
    return onTap == null
        ? Semantics(container: true, label: label, excludeSemantics: true, child: shown)
        : TapArea(onTap: onTap, label: label, isChosen: isOpen ? true : null, child: shown);
  }
}

/// Fills the row a little past its own edges, so its words don't touch the edge of the colour.
class _OpenRowPainter extends CustomPainter {
  _OpenRowPainter(this.look);

  final Look look;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRRect(
    RRect.fromLTRBR(-8, 1, size.width + 8, size.height, Radius.circular(look.innerCorner)),
    Paint()..color = look.openRow,
  );

  @override
  bool shouldRepaint(_OpenRowPainter old) => old.look != look;
}
