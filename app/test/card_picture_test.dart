import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/accounts/card_photos.dart';
import 'package:sumbeam/accounts/my_photo_page.dart';
import 'package:sumbeam/loading/read_money.dart';
import 'package:sumbeam/loading/rows.dart';
import 'package:sumbeam/money/account.dart';
import 'package:sumbeam/money/card_picture.dart';
import 'package:sumbeam/money/changes.dart';
import 'package:sumbeam/money/days.dart';
import 'package:sumbeam/money/money_store.dart';
import 'package:sumbeam/saving/changes_between.dart';
import 'package:sumbeam/saving/saved.dart';
import 'package:sumbeam/shared/open_page.dart';

import 'support.dart';

/// A card's picture (CC22). Everything here is invented.
void main() {
  test('the picture is saved and loaded, and the photo itself is never saved', () {
    final tables = Tables({
      'accounts': [
        {'id': 'card', 'name': 'Sample card', 'type': 'card', 'status': 'open'},
      ],
    });
    final money = readMoney(tables, today: day(2026, 12, 30));
    final after = money.withPicture('Sample card', const CardPicture(kind: PictureKind.photo, colour: 3));
    final row = changesBetween(money, after, Saved.from(tables, money), now: DateTime.utc(2026, 12, 30)).single.row;
    expect(row, {'id': 'card', 'picture': 'photo', 'picture_colour': 3});

    tables['accounts'].single.addAll({'picture': 'drawn', 'picture_colour': 3});
    final loaded = readMoney(tables, today: day(2026, 12, 30)).accountCalled('Sample card')!;
    expect(loaded.picture, const CardPicture(kind: PictureKind.drawn, colour: 3));
  });

  test('a card shows its bank’s picture when there is one, else the drawn card, and a photo only where it is', () {
    Account card(String name, [PictureKind? kind]) => Account(
      name: name,
      kind: AccountKind.card,
      amount: 0,
      picture: CardPicture(kind: kind),
    );
    expect(shownPicture(card('BRAC card'), hasPhoto: false), PictureKind.bank);
    expect(shownPicture(card('Sample card'), hasPhoto: false), PictureKind.drawn);
    expect(shownPicture(card('Sample card', PictureKind.bank), hasPhoto: false), PictureKind.drawn);
    expect(shownPicture(card('BRAC card', PictureKind.photo), hasPhoto: false), PictureKind.bank);
    expect(shownPicture(card('BRAC card', PictureKind.photo), hasPhoto: true), PictureKind.photo);
  });

  testWidgets('a tap on the card’s picture opens "Card picture", where a colour chooses the drawn card', (t) async {
    await openApp(t);
    await tap(t, 'Accounts');
    await tap(t, RegExp('^BRAC card,'));
    await tap(t, 'Card picture');
    expect(find.text('Bank’s picture'), findsOneWidget);
    await tap(t, 'Gold card');
    final card = MoneyScope.read(t.element(find.text('Drawn card'))).now.accountCalled('BRAC card')!;
    expect(card.picture, const CardPicture(kind: PictureKind.drawn, colour: 3));
    await tap(t, 'Bank’s picture');
    final back = MoneyScope.read(t.element(find.text('Drawn card'))).now.accountCalled('BRAC card')!;
    expect(back.picture, const CardPicture(kind: PictureKind.bank, colour: 3), reason: 'the colour is kept');
  });

  testWidgets('"Use this photo" keeps only the framed card, with the band burned in', (t) async {
    await openApp(t);
    await tap(t, 'Accounts');
    await tap(t, RegExp('^BRAC card,'));
    final photo = (await t.runAsync(() => inventedPhoto(const Size(800, 600))))!;
    openFullPage(t.element(find.textContaining('BRAC card').first), MyPhotoPage('BRAC card', photo: photo));
    // Reading the photo and drawing the kept one take real time, which widget tests don't have by themselves.
    Future<void> settle() async {
      for (var i = 0; i < 5; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await t.pump();
      }
    }

    await settle();
    expect(find.text('Front only. Cover the number.'), findsOneWidget);
    await t.tap(find.text('Use this photo'));
    await settle();
    await t.pumpAndSettle();
    expect(find.text('Front only. Cover the number.'), findsNothing);
    final card = MoneyScope.read(t.element(find.textContaining('BRAC card').first)).now.accountCalled('BRAC card')!;
    expect(card.picture.kind, PictureKind.photo);
    final kept = CardPhotosScope.of(t.element(find.textContaining('BRAC card').first)).of(card)!;
    final size = await t.runAsync(() async {
      final image = (await (await ui.instantiateImageCodec(kept)).getNextFrame()).image;
      return Size(image.width.toDouble(), image.height.toDouble());
    });
    expect(size, const Size(304, 192), reason: 'only the card’s frame, twice the page’s picture');
  });
}
