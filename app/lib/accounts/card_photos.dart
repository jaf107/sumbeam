import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import '../lock/kept_on_phone.dart';
import '../money/account.dart';

/// The person's card photos, kept only on this phone or browser (CC22). Each is cropped to the card, with the number
/// covered, so the number is never kept. Never sent to the server and never in a backup.
class CardPhotos extends ChangeNotifier {
  CardPhotos(this._kept);

  final KeptOnPhone _kept;

  String _name(Account card) => 'card-photo:${card.mark}';

  Uint8List? of(Account card) => switch (_kept.read(_name(card))) {
    final kept? => base64Decode(kept),
    null => null,
  };

  void keep(Account card, Uint8List png) {
    _kept.write(_name(card), base64Encode(png));
    notifyListeners();
  }
}

class CardPhotosScope extends InheritedNotifier<CardPhotos> {
  const CardPhotosScope({super.key, required CardPhotos photos, required super.child}) : super(notifier: photos);

  static CardPhotos of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CardPhotosScope>()!.notifier!;
}
