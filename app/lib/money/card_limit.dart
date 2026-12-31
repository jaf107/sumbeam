import 'taka.dart';

/// "One limit", or a taka part and a dollar part, each with its own limit (CC19).
enum LimitKind { one, parts }

/// How a card's limit works, and what its bank says is left (CC21). Shown on the card's page only, and never counted
/// as money the person has.
class CardLimit {
  const CardLimit({
    this.kind,
    this.isChosen = false,
    this.taka,
    this.dollar,
    this.takaLeft,
    this.dollarLeft,
    this.steadySince,
  });

  static const none = CardLimit();

  /// The person's choice, or else what the alerts showed. Null while neither says.
  final LimitKind? kind;

  /// The person chose [kind] on "Card limit" or in the Inbox. The alerts never change it then.
  final bool isChosen;

  /// The one limit, or the taka part's, in poisha. Null until the person types it.
  final int? taka;

  /// The dollar part's limit, in cents. Only with [LimitKind.parts].
  final int? dollar;

  /// What the bank's latest sure alert says is left of each part, with every later payment counted. Null without one.
  final int? takaLeft;
  final int? dollarLeft;

  /// The first of two alerts, days apart, that agree on what is left (CC24). Null when no two do.
  final DateTime? steadySince;

  bool get hasParts => kind == LimitKind.parts;

  /// What the person saved. The alerts' guess isn't saved.
  LimitKind? get chosenKind => isChosen ? kind : null;

  /// After the person saved "Card limit" or answered the Inbox. A null [kind] keeps the alerts' guess.
  CardLimit withChosen(LimitKind? kind, LimitKind? guessed, {required int? taka, required int? dollar}) => CardLimit(
    kind: kind ?? guessed,
    isChosen: kind != null,
    taka: taka,
    dollar: kind == LimitKind.parts ? dollar : null,
    takaLeft: takaLeft,
    dollarLeft: dollarLeft,
    steadySince: steadySince,
  );

  /// The limit less what is owed, less what the bank says is left (CC24). Above zero, a charge is missing; below, a
  /// payment. Only for an open card with one limit typed, owing and within it, once two alerts agree.
  int? gapWith(int owed) {
    final (limit, left) = (taka, takaLeft);
    if (kind != LimitKind.one || limit == null || left == null || steadySince == null) return null;
    if (owed <= 0 || owed > limit) return null;
    final gap = limit - left - owed;
    return gap == 0 ? null : gap;
  }

  /// The taka part's left, or the one limit's: the bank's word if sure, else the limit minus what is owed.
  // ponytail: a card with two parts and no sure taka alert counts all it owes against the taka part.
  int? takaLeftOr(int owed) => taka == null ? null : takaLeft ?? taka! - owed;

  // ponytail: with no sure dollar alert, nothing is known to be used of the dollar part.
  int? get dollarLeftOr => dollar == null ? null : dollarLeft ?? dollar;

  /// A dollar part that owes, which is counted at the last known rate, so what is owed is marked "~৳".
  bool get isRough => hasParts && dollar != null && (dollarLeftOr ?? dollar!) < dollar!;

  @override
  bool operator ==(Object other) =>
      other is CardLimit &&
      other.chosenKind == chosenKind &&
      other.taka == taka &&
      other.dollar == dollar &&
      other.kind == kind &&
      other.takaLeft == takaLeft &&
      other.dollarLeft == dollarLeft &&
      other.steadySince == steadySince;

  @override
  int get hashCode => Object.hash(chosenKind, kind, taka, dollar, takaLeft, dollarLeft, steadySince);
}

/// "$915". Cents are rounded away, as poisha are.
String showDollars(int cents) => '${cents < 0 ? '−' : ''}\$${foreignDigits(cents)}';
