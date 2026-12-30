import '../look/logos.dart';
import 'account.dart';

/// The bank's sample picture, a drawn card, or the person's own photo, which stays on the device (CC22).
enum PictureKind { bank, drawn, photo }

/// The picture the person chose for a card. Empty until they choose.
class CardPicture {
  const CardPicture({this.kind, this.colour = 0});

  static const none = CardPicture();

  final PictureKind? kind;

  /// The place of the drawn card's colour in `drawnColours`. Kept while another picture is chosen.
  final int colour;

  @override
  bool operator ==(Object other) => other is CardPicture && other.kind == kind && other.colour == colour;

  @override
  int get hashCode => Object.hash(kind, colour);
}

/// The banks' sample pictures in `cards/`. A bank with no picture here gets the drawn card.
const _bankPictures = {Logo.brac: 'cards/brac_visa_signature.webp', Logo.ebl: 'cards/ebl_visa_signature.jpg'};

String? bankPictureOf(Account card) => _bankPictures[card.ownLogo];

/// What the card shows. A photo only on the device that has it; else the bank's picture when there is one, else the
/// drawn card.
PictureKind shownPicture(Account card, {required bool hasPhoto}) {
  final hasBank = bankPictureOf(card) != null;
  return switch (card.picture.kind) {
    PictureKind.photo when hasPhoto => PictureKind.photo,
    PictureKind.drawn => PictureKind.drawn,
    _ => hasBank ? PictureKind.bank : PictureKind.drawn,
  };
}
