import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/words.dart';
import '../money/account.dart';
import '../money/card_picture.dart';
import '../shared/account_icon.dart';
import 'card_photos.dart';

/// The drawn card's colours. White can be read on each. A card keeps the place of its colour, so new ones go at the
/// end.
const drawnColours = [Color(0xff23395d), Color(0xff5b3a6e), Color(0xff3a3f44), Color(0xff8a6a1f), Color(0xff4a6b7c)];

/// A card's front at [width], with a card's shape. The bank's picture, the drawn card and the photo all fill the same
/// frame, so changing the picture never moves anything. Grey for a closed card.
class CardFace extends StatelessWidget {
  const CardFace(this.card, {super.key, this.width = 152, this.kind});

  final Account card;
  final double width;

  /// Shows this kind instead of the card's own, for the rows on "Card picture".
  final PictureKind? kind;

  static const ratio = 1.586; // a bank card's width to its height

  @override
  Widget build(BuildContext context) {
    final photo = CardPhotosScope.of(context).of(card);
    final shown = kind ?? shownPicture(card, hasPhoto: photo != null);
    final face = switch (shown) {
      PictureKind.bank => Image.asset(bankPictureOf(card)!, fit: BoxFit.cover),
      PictureKind.photo when photo != null => Image.memory(photo, fit: BoxFit.cover, gaplessPlayback: true),
      PictureKind.photo => const CoveredBand(),
      _ => DrawnCard(card, isSmall: width < 100),
    };
    final framed = ClipRRect(
      borderRadius: BorderRadius.circular(width * 10 / 152),
      child: SizedBox(width: width, height: width / ratio, child: face),
    );
    return Semantics(
      image: true,
      label:
          '${card.name}, ${switch (shown) {
            PictureKind.bank => 'the bank’s picture',
            PictureKind.photo => 'your photo',
            PictureKind.drawn => 'a drawn card',
          }}',
      child: ExcludeSemantics(child: card.isClosed ? greyed(framed) : framed),
    );
  }
}

/// A plain card in the colour the person chose, with a chip and the card's name.
class DrawnCard extends StatelessWidget {
  const DrawnCard(this.card, {super.key, this.isSmall = false});

  final Account card;
  final bool isSmall;

  @override
  Widget build(BuildContext context) {
    final colour = drawnColours[card.picture.colour.clamp(0, drawnColours.length - 1)];
    return ColoredBox(
      color: colour,
      child: LayoutBuilder(
        builder: (context, box) {
          final unit = box.maxWidth / 152;
          return Stack(
            children: [
              Positioned(
                left: 12 * unit,
                top: 36 * unit,
                width: 22 * unit,
                height: 16 * unit,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xffd8c27a),
                    borderRadius: BorderRadius.circular(3 * unit),
                  ),
                ),
              ),
              if (!isSmall)
                Positioned(
                  left: 10,
                  right: 10,
                  top: 8,
                  child: Words(card.name, size: WordSize.small, heavy: true, color: const Color(0xffffffff)),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// The grey band that covers a card's number, with the eye-off icon. Also the "My photo" row's small picture.
class CoveredBand extends StatelessWidget {
  const CoveredBand({super.key, this.height});

  /// Fills its space when left out.
  final double? height;

  static const colour = Color(0xff8a8f93);

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    color: colour,
    alignment: Alignment.center,
    child: LineIcon(AppIcon.eyeOff, size: (height ?? 24) * 0.6, color: const Color(0xffffffff)),
  );
}
