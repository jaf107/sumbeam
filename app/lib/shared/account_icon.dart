import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/service_logo.dart';
import '../money/account.dart';
import '../money/money_store.dart';
import '../settings/settings.dart';

/// The colours a person can give a logo. White can be read on each of them, in light and dark. An account keeps the
/// place of its colour in this list, so new ones go at the end.
const logoColours = [
  ('Green', Color(0xff1f5f4f)),
  ('Blue', Color(0xff2456a6)),
  ('Purple', Color(0xff6a3fa0)),
  ('Pink', Color(0xffb83268)),
  ('Red', Color(0xffb3261e)),
  ('Orange', Color(0xffb4500a)),
  ('Brown', Color(0xff7a4a1e)),
  ('Black', Color(0xff26302d)),
];

/// Which of [logoColours] an account has. Until the person picks one, each bank has its own.
int logoColourOf(Account account) {
  final picked = account.iconColour ?? account.logo?.index ?? 0;
  return picked < logoColours.length ? picked : 0;
}

/// The square with a line icon that most rows start with.
class IconTile extends StatelessWidget {
  const IconTile(this.icon, {super.key, this.fill});

  final AppIcon icon;
  final Fill? fill;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final fill = this.fill ?? Fill(look.tint, look.ink);
    return Container(
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: look.box(fill.color, outlineWidth: 1.5),
      child: LineIcon(icon, size: 20, color: fill.text),
    );
  }
}

/// A service's real icon, such as Gmail's. It is always on white, as Google asks, in the dark too.
class ServiceTile extends StatelessWidget {
  const ServiceTile(this.logo, {super.key, this.size = 38, this.isRound = false});

  final ServiceLogo logo;
  final double size;
  final bool isRound;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xffffffff),
        borderRadius: BorderRadius.circular(isRound ? size / 2 : look.corner),
        border: Border.all(color: look.line, strokeAlign: BorderSide.strokeAlignOutside),
      ),
      child: ServiceIcon(logo, size: size * 0.56),
    );
  }
}

/// An account's logo, in the colours chosen under Settings. A card's tile is wider than it is high.
/// Without a logo it is the simple icon.
class AccountIcon extends StatelessWidget {
  const AccountIcon(this.account, {super.key, this.size = 38, this.shade, this.plain});

  final Account account;
  final double size;

  /// The shade that says how large its amount is, on a list with a bar above it.
  final Fill? shade;

  /// Shown instead of the usual tile when there is no logo.
  final Widget? plain;

  @override
  Widget build(BuildContext context) {
    final logo = account.logo;
    final shade = this.shade;
    if (logo == null) return plain ?? IconTile(account.kind.icon, fill: shade);
    final look = Look.of(context);
    final colours = MoneyScope.of(context).now.settings.logoColours;
    final fill = switch (colours) {
      LogoColours.theirOwn => null,
      LogoColours.theme => shade ?? Fill(look.tint, look.ink),
      LogoColours.chosen => Fill(logoColours[logoColourOf(account)].$2, const Color(0xffffffff)),
    };
    final picture = size * (account.isCard ? 0.56 : 0.76);
    final corner = size < 30 ? 6.0 : look.corner;
    final tile = Container(
      width: size,
      height: account.isCard ? size * 0.72 : size,
      alignment: Alignment.center,
      // Their own colours are made for white, in the dark too.
      decoration: look.outline == null && fill == null
          ? BoxDecoration(
              color: const Color(0xffffffff),
              borderRadius: BorderRadius.circular(corner),
              border: Border.all(color: look.line, strokeAlign: BorderSide.strokeAlignOutside),
            )
          : look.box(fill?.color ?? const Color(0xffffffff), corner: corner, outlineWidth: 1.5),
      child: Image.asset(
        fill == null ? logo.picture : logo.shape,
        width: picture,
        height: picture,
        color: fill?.text,
        filterQuality: FilterQuality.medium,
        excludeFromSemantics: true,
      ),
    );
    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          tile,
          if (shade != null && colours != LogoColours.theme)
            Positioned(
              right: -4,
              bottom: account.isCard ? 2 : -4,
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(color: look.card, borderRadius: BorderRadius.circular(6)),
                child: Container(
                  width: 11,
                  height: 11,
                  decoration: look.box(shade.color, corner: 4, outlineWidth: 1.5),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A closed card's picture, in greys.
Widget greyed(Widget picture) => ColorFiltered(
  colorFilter: const ColorFilter.matrix([
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0, 0, 0, 1, 0,
  ]),
  child: picture,
);
