import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/widgets.dart';
import 'package:image_picker/image_picker.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../money/account.dart';
import '../money/card_picture.dart';
import '../money/changes.dart';
import '../money/money_store.dart';
import '../shared/choice_sheet.dart';
import '../shared/detail_page.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';
import '../shared/tap_area.dart';
import 'card_face.dart';
import 'card_photos.dart';
import 'forget_file.dart';
import 'my_photo_page.dart';

/// Which picture a card shows: the bank's, a drawn card in one of five colours, or the person's photo (CC22).
class CardPicturePage extends StatelessWidget {
  const CardPicturePage(this.cardName, {super.key});

  final String cardName;

  @override
  Widget build(BuildContext context) {
    final store = MoneyScope.of(context);
    final card = store.now.accountCalled(cardName);
    if (card == null) return const DetailPage(title: 'Card picture');
    final shown = shownPicture(card, hasPhoto: CardPhotosScope.of(context).of(card) != null);
    void choose(PictureKind kind, [int? colour]) =>
        store.change(store.now.withPicture(cardName, CardPicture(kind: kind, colour: colour ?? card.picture.colour)));
    final isDrawn = shown == PictureKind.drawn;
    return DetailPage(
      title: 'Card picture',
      children: [
        ListCard(
          children: [
            // A card with no bank picture starts on the drawn card, so it has no row for one.
            if (bankPictureOf(card) != null)
              _Option(
                card,
                kind: PictureKind.bank,
                name: 'Bank’s picture',
                isChosen: shown == PictureKind.bank,
                hasLine: false,
                onTap: () => choose(PictureKind.bank),
              ),
            _Option(
              card,
              kind: PictureKind.drawn,
              name: 'Drawn card',
              isChosen: isDrawn,
              hasLine: bankPictureOf(card) != null,
              onTap: () => choose(PictureKind.drawn),
            ),
            _Colours(card.picture.colour, isDrawn: isDrawn, onTap: (i) => choose(PictureKind.drawn, i)),
            _Option(
              card,
              kind: PictureKind.photo,
              name: 'My photo',
              detail: 'Only on this device',
              isChosen: shown == PictureKind.photo,
              hasArrow: true,
              onTap: () => pickPhoto(context, card),
            ),
          ],
        ),
      ],
    );
  }
}

/// Takes a photo or picks one from the phone's photos, then opens "My photo". The web and a computer have no camera
/// here, so they open only the photos.
void pickPhoto(BuildContext context, Account card) {
  final hasCamera = !kIsWeb && {TargetPlatform.iOS, TargetPlatform.android}.contains(defaultTargetPlatform);
  if (!hasCamera) {
    _pick(context, card, ImageSource.gallery);
    return;
  }
  showChoices(
    context,
    title: 'My photo',
    choices: [
      SheetChoice(name: 'Take a photo', icon: AppIcon.phone, onTap: () => _pick(context, card, ImageSource.camera)),
      SheetChoice(name: 'Choose a photo', icon: AppIcon.card, onTap: () => _pick(context, card, ImageSource.gallery)),
    ],
  );
}

Future<void> _pick(BuildContext context, Account card, ImageSource source) async {
  // ponytail: no size cap beyond the picker's; a card photo is small next to what a phone can hold open.
  final picked = await ImagePicker().pickImage(source: source, maxWidth: 2000, requestFullMetadata: false);
  if (picked == null || !context.mounted) return;
  final bytes = await picked.readAsBytes();
  // The whole photo shows the number. Only the page's copy in memory is left, until it closes.
  await forgetFile(picked.path);
  if (!context.mounted) return;
  openFullPage(context, MyPhotoPage(card.name, photo: bytes));
}

class _Option extends StatelessWidget {
  const _Option(
    this.card, {
    required this.kind,
    required this.name,
    this.detail = '',
    required this.isChosen,
    this.hasLine = true,
    this.hasArrow = false,
    required this.onTap,
  });

  final Account card;
  final PictureKind kind;
  final String name;
  final String detail;
  final bool isChosen;
  final bool hasLine;
  final bool hasArrow;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasPhoto = CardPhotosScope.of(context).of(card) != null;
    final thumb = kind == PictureKind.photo && !hasPhoto
        ? ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: Container(
              width: 48,
              height: 48 / CardFace.ratio,
              color: Look.of(context).line,
              alignment: Alignment.center,
              child: const CoveredBand(height: 10),
            ),
          )
        : CardFace(card, width: 48, kind: kind);
    return TapArea(
      onTap: onTap,
      label: [name, detail].where((part) => part.isNotEmpty).join(', '),
      isChosen: isChosen,
      child: ListRow(
        picture: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 10,
          children: [
            _Tick(isChosen),
            Opacity(opacity: isChosen || kind == PictureKind.photo ? 1 : 0.4, child: thumb),
          ],
        ),
        name: name,
        detail: detail,
        hasLine: hasLine,
        hasArrow: hasArrow,
      ),
    );
  }
}

class _Tick extends StatelessWidget {
  const _Tick(this.isOn);

  final bool isOn;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return SizedBox.square(
      dimension: 22,
      child: isOn ? LineIcon(AppIcon.check, size: 20, color: look.ink, thickness: 2.6) : null,
    );
  }
}

/// The five colours, always shown so nothing moves. Faint while another picture is chosen, when the last colour
/// keeps only a faint ring.
class _Colours extends StatelessWidget {
  const _Colours(this.chosen, {required this.isDrawn, required this.onTap});

  final int chosen;
  final bool isDrawn;
  final ValueChanged<int> onTap;

  static const _names = ['Blue', 'Purple', 'Grey', 'Gold', 'Teal'];

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 26, bottom: 4),
      child: Opacity(
        opacity: isDrawn ? 1 : 0.4,
        child: Row(
          children: [
            for (final (i, colour) in drawnColours.indexed)
              TapArea(
                onTap: () => onTap(i),
                label: '${_names[i]} card',
                isChosen: isDrawn && i == chosen,
                child: SizedBox.square(
                  dimension: 44,
                  child: Center(
                    child: Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: colour,
                        shape: BoxShape.circle,
                        border: i == chosen
                            ? Border.all(color: look.ink, width: isDrawn ? 3 : 1.5)
                            : Border.all(color: colour, width: 0),
                      ),
                      child: isDrawn && i == chosen
                          ? const LineIcon(AppIcon.check, size: 16, color: Color(0xffffffff), thickness: 3)
                          : null,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
