import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/money_store.dart';
import 'account_icon.dart';

/// An account's logo and name in one line, to say where money left or arrived.
class AccountBadge extends StatelessWidget {
  const AccountBadge(this.name, {super.key, this.isLarge = false});

  final String name;

  /// On a page of its own it stands in a rounded shape. In a list it is only small words.
  final bool isLarge;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final account = MoneyScope.of(context).now.accountCalled(name);
    final size = isLarge ? 24.0 : 18.0;
    final plain = LineIcon(account?.kind.icon ?? AppIcon.wallet, size: size - 2, color: look.ink);
    final both = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: isLarge ? 8 : 6,
      children: [
        if (account == null) plain else AccountIcon(account, size: size, plain: plain),
        Flexible(child: Words(name, size: isLarge ? WordSize.body : WordSize.small, heavy: true)),
      ],
    );
    if (!isLarge) return both;
    return Container(
      constraints: const BoxConstraints(minHeight: 38),
      padding: const EdgeInsets.fromLTRB(9, 6, 14, 6),
      decoration: look.box(look.tint, corner: 19, outlineWidth: 1.5),
      child: both,
    );
  }
}

/// An icon on a round spot.
class RoundIcon extends StatelessWidget {
  const RoundIcon(this.icon, this.fill, {super.key, this.size = 40});

  final AppIcon icon;
  final Fill fill;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: Look.of(context).box(fill.color, corner: size / 2, outlineWidth: 1.5),
    child: LineIcon(icon, size: size * 0.54, color: fill.text, thickness: 2),
  );
}
