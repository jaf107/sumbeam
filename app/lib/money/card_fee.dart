import 'days.dart';

/// What a bank counts towards waiving a card's yearly fee.
enum FeeCount {
  purchases('purchases', 'Number of purchases'),
  spending('spent', 'Amount spent'),
  points('points', 'Reward points');

  const FeeCount(this.unit, this.name);

  final String unit;
  final String name;
}

/// One way to avoid the fee, such as 24 purchases in a year.
class FeeTarget {
  const FeeTarget(this.by, this.needed, {this.correction = 0});

  final FeeCount by;

  /// Purchases or points as a plain number, spending in poisha.
  final int needed;

  /// Added to what Sumbeam counted, so that the sum is what the person said. Points come only from the person.
  final int correction;

  FeeTarget withNeeded(int needed) => FeeTarget(by, needed, correction: correction);
  FeeTarget withCorrection(int correction) => FeeTarget(by, needed, correction: correction);
}

/// The rule for one card's yearly fee. The person writes it, so it works for any card and any deal.
class CardFee {
  const CardFee({
    this.target,
    this.second,
    this.startsOn,
    this.isUnsure = false,
    this.fee,
    this.mustAsk,
    this.isWaived = false,
    this.isRedeemed = false,
    this.leftOut = const {},
    this.alsoCards = const {},
    this.isChargeWrong = false,
    this.keptCharge,
  });

  /// Null when the person pays no fee on this card.
  final FeeTarget? target;

  /// Reaching either one is enough.
  final FeeTarget? second;

  /// The first day of the card's year. Null when the person isn't sure, and then there is no deadline.
  final DateTime? startsOn;

  /// The person doesn't know what was counted before Sumbeam, so the count is "at least".
  final bool isUnsure;

  /// In poisha, with VAT.
  final int? fee;

  /// Whether the person has to ask the bank. Null for not sure.
  final bool? mustAsk;

  /// The person says the bank waived it. Reaching the target alone never sets this.
  final bool isWaived;

  /// Points only: the person used them for the fee.
  final bool isRedeemed;

  /// Purchases the person doesn't want counted, by entry id.
  final Set<String> leftOut;

  /// Other cards whose purchases count too.
  final Set<String> alsoCards;

  /// The fee shouldn't have been charged: the target was reached, or the card has none.
  final bool isChargeWrong;

  /// The charge the bank didn't take back, by entry id.
  final String? keptCharge;

  bool get hasNoFee => target == null;

  /// The day the bank charges the next fee.
  DateTime? get endsOn => startsOn == null ? null : _yearLater(startsOn!);

  List<FeeTarget> get targets => [?target, ?second];

  /// The count starts again. Points stay, because the bank doesn't take them away.
  CardFee newYear(DateTime startsOn, {required bool wasReached}) {
    FeeTarget? again(FeeTarget? one) => one == null || one.by == FeeCount.points ? one : one.withCorrection(0);
    return copyWith(
      target: again(target),
      second: (again(second),),
      startsOn: (startsOn,),
      isUnsure: false,
      isWaived: false,
      isRedeemed: false,
      isChargeWrong: wasReached,
    );
  }

  /// Values in brackets can also be set to null.
  CardFee copyWith({
    FeeTarget? target,
    (FeeTarget?,)? second,
    (DateTime?,)? startsOn,
    bool? isUnsure,
    int? fee,
    (bool?,)? mustAsk,
    bool? isWaived,
    bool? isRedeemed,
    Set<String>? leftOut,
    Set<String>? alsoCards,
    bool? isChargeWrong,
    String? keptCharge,
  }) => CardFee(
    target: target ?? this.target,
    second: second == null ? this.second : second.$1,
    startsOn: startsOn == null ? this.startsOn : startsOn.$1,
    isUnsure: isUnsure ?? this.isUnsure,
    fee: fee ?? this.fee,
    mustAsk: mustAsk == null ? this.mustAsk : mustAsk.$1,
    isWaived: isWaived ?? this.isWaived,
    isRedeemed: isRedeemed ?? this.isRedeemed,
    leftOut: leftOut ?? this.leftOut,
    alsoCards: alsoCards ?? this.alsoCards,
    isChargeWrong: isChargeWrong ?? this.isChargeWrong,
    keptCharge: keptCharge ?? this.keptCharge,
  );
}

/// The year that ends on the last day of [month], the next time it comes.
DateTime yearEndingIn(int month, {required DateTime today}) {
  final thisYear = DateTime.utc(today.year, month).lastOfMonth;
  final end = thisYear.isBefore(today) ? DateTime.utc(today.year + 1, month).lastOfMonth : thisYear;
  return sameDayIn(end.year - 1, end);
}

DateTime _yearLater(DateTime day) => sameDayIn(day.year + 1, day);

/// The same date in another year. 29 February becomes the 28th when that year has none.
DateTime sameDayIn(int year, DateTime day) {
  final last = DateTime.utc(year, day.month).lastOfMonth;
  return day.day > last.day ? last : DateTime.utc(year, day.month, day.day);
}
