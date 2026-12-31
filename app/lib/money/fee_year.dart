import 'account.dart';
import 'card_fee.dart';
import 'days.dart';
import 'entry.dart';
import 'my_money.dart';
import 'taka.dart';

/// How far a card is towards waiving this year's fee. It works everything out and draws nothing.
class FeeYear {
  FeeYear._(this.fee, this.purchases, this.charge, this.today);

  /// Brings a card's rule up to today: when its year is over, the count starts again.
  static FeeYear? of(MyMoney money, Account card) {
    var fee = card.fee;
    if (fee == null) return null;
    final charge = money.yearlyFeeOn(card.name);
    if (fee.hasNoFee) return FeeYear._(fee, const [], charge, money.today);
    while (true) {
      final next = _nextStart(fee!, charge, money.today);
      if (next == null) break;
      final before = FeeYear._(fee, _purchases(money, card.name, fee, until: next), charge, next);
      fee = fee.newYear(next, wasReached: before.isReached);
    }
    return FeeYear._(fee, _purchases(money, card.name, fee), charge, money.today);
  }

  /// The day a new year began, when one did. The bank often charges the fee some weeks early.
  static DateTime? _nextStart(CardFee fee, Entry? charge, DateTime today) {
    final end = fee.endsOn;
    final hasNewCharge = charge != null && (end == null || charge.day.isAfter(end.plusDays(-60)));
    if (hasNewCharge) return charge.day;
    return end != null && today.isAfter(end) ? end : null;
  }

  static List<Entry> _purchases(MyMoney money, String card, CardFee fee, {DateTime? until}) => latestFirst(
    money.entries.where(
      (e) =>
          (e.account == card || fee.alsoCards.contains(e.account)) &&
          _isPurchase(e) &&
          (fee.startsOn == null || !e.day.isBefore(fee.startsOn!)) &&
          (until == null || e.day.isBefore(until)),
    ),
  );

  /// Cash, bill payments and bKash top-ups are moves, so they never get this far.
  static bool _isPurchase(Entry entry) => entry.kind == EntryKind.spent && entry.interest == null && entry.fee == null;

  final CardFee fee;

  /// Everything that may count, newest first, with what the person left out.
  final List<Entry> purchases;

  /// The latest yearly fee the card charged.
  final Entry? charge;
  final DateTime today;

  late final List<Entry> counted = [...purchases.where((e) => !fee.leftOut.contains(e.id))];

  /// What Sumbeam saw by itself. A friend paying a share back doesn't change what went on the card.
  int seen(FeeTarget target) => switch (target.by) {
    FeeCount.purchases => counted.length,
    FeeCount.spending => counted.fold(0, (sum, e) => sum + e.wholeAmount),
    FeeCount.points => 0,
  };

  int have(FeeTarget target) {
    final sum = target.correction + seen(target);
    return sum < 0 ? 0 : sum;
  }

  /// The one that is closest, when there are two ways.
  late final FeeTarget? main = fee.targets.fold(
    null,
    (best, one) => best == null || have(one) * best.needed > have(best) * one.needed ? one : best,
  );

  double get share => main == null ? 0 : (have(main!) / main!.needed).clamp(0, 1);
  bool get isReached => main != null && have(main!) >= main!.needed;
  int get _left => main!.needed - have(main!);

  bool get canRedeem => isReached && main!.by == FeeCount.points && !fee.isRedeemed && !fee.isWaived;
  bool get canAsk => isReached && main!.by != FeeCount.points && fee.mustAsk != false && !fee.isWaived;

  /// In the last 60 days, with less than the time gone by would need.
  bool get isBehind {
    final end = fee.endsOn;
    if (main == null || end == null || fee.isUnsure || fee.isWaived || isReached) return false;
    final daysLeft = end.difference(today).inDays;
    return daysLeft <= 60 && have(main!) * 365 < main!.needed * (365 - daysLeft);
  }

  /// A fee arrived on a card that shouldn't have one.
  bool get hasSurprise => fee.hasNoFee && !fee.isChargeWrong && _isOpen;

  /// The fee was charged though it should have been waived. The person asks the bank to take it back.
  bool get shouldReverse => fee.isChargeWrong && _isOpen;
  bool get wasReversed => fee.isChargeWrong && charge != null && charge!.amount == 0;
  bool get wasKept => fee.isChargeWrong && charge != null && charge!.id == fee.keptCharge;
  bool get _isOpen => charge != null && charge!.amount > 0 && charge!.id != fee.keptCharge;

  /// For the card's line in Accounts. Null when there is nothing to do.
  String? get note => shouldReverse
      ? 'Fee charged, ask the bank'
      : hasSurprise
      ? 'Has your deal ended?'
      : canRedeem
      ? 'Points ready to redeem'
      : canAsk
      ? 'Fee target reached'
      : isBehind
      ? 'Fee target falling behind'
      : null;

  String get title {
    if (fee.hasNoFee) return hasSurprise ? 'Has your deal ended?' : 'You don’t pay a fee';
    if (fee.isWaived) return 'Fee waived';
    final main = this.main!;
    if (isReached) return main.by == FeeCount.points ? 'Enough points' : 'Target reached by our count';
    final now = have(main);
    if (fee.isUnsure) return 'At least ${inWords(main.by, now)}';
    return '${feeNumber(main.by, now)} of ${inWords(main.by, main.needed)}';
  }

  String get detail {
    if (fee.hasNoFee) {
      return hasSurprise
          ? '${showTaka(charge!.amount)} was charged on ${charge!.day.longName}'
          : 'Sumbeam tells you if one arrives';
    }
    if (fee.isWaived) return 'You told Sumbeam the bank waived it';
    if (fee.isRedeemed) return 'Redeemed. Sumbeam watches for the fee.';
    final end = fee.endsOn;
    final by = end == null ? '. Fee date not known.' : ' by ${end.longName}';
    if (canRedeem) return 'Redeem them in your bank’s app${end == null ? '' : by}';
    if (isReached) {
      return switch (fee.mustAsk) {
        true => 'Ask your bank to waive it',
        false => 'Your bank should waive it by itself',
        null => 'Check if you need to ask your bank',
      };
    }
    final main = this.main!;
    if (fee.isUnsure) {
      return 'You need ${feeNumber(main.by, main.needed)}${end == null ? by : '$by.'} Earlier ones may be missing.';
    }
    return '${feeNumber(main.by, _left)} more$by${isBehind ? '. You’re falling behind.' : ''}';
  }

  /// Puts the fee beside what is left, so nobody spends more than the fee to avoid it.
  String get advice {
    final amount = fee.fee;
    if (fee.hasNoFee || amount == null || fee.isWaived || fee.isRedeemed) return '';
    final isDear = !isReached && main!.by == FeeCount.spending && _left > amount;
    return isDear
        ? 'The fee is ${showTaka(amount)}. Don’t spend extra just to avoid it.'
        : 'The fee is ${showTaka(amount)} a year.';
  }
}

/// "24", or "৳1,50,000" for spending.
String feeNumber(FeeCount by, int number) => by == FeeCount.spending ? showTaka(number) : digits(taka(number));

/// "24 purchases", "1 purchase" or "৳1,50,000 spent".
String inWords(FeeCount by, int number) {
  final unit = number == 1 && by != FeeCount.spending ? by.unit.substring(0, by.unit.length - 1) : by.unit;
  return '${feeNumber(by, number)} $unit';
}

extension CardFees on MyMoney {
  /// A closed card's fee isn't tracked. Its rule stays, for when it opens again.
  FeeYear? feeYearOf(Account card) => card.isClosed ? null : FeeYear.of(this, card);

  Entry? yearlyFeeOn(String card) =>
      latestFirst(entries.where((e) => e.account == card && e.fee == Fee.yearly)).firstOrNull;

  /// Null stops tracking.
  MyMoney withFee(String card, CardFee? fee) =>
      copyWith(accounts: [for (final a in accounts) a.name == card ? a.withFee(fee) : a]);

  /// The person says how much they have. Sumbeam keeps counting from there.
  MyMoney withFeeCount(Account card, int have, {bool isSecond = false}) {
    final year = feeYearOf(card)!;
    FeeTarget right(FeeTarget target) => target.withCorrection(have - year.seen(target));
    final fee = year.fee;
    return withFee(
      card.name,
      isSecond
          ? fee.copyWith(second: (right(fee.second!),))
          : fee.copyWith(target: right(fee.target!), isUnsure: false, isRedeemed: false),
    );
  }

  /// Another date counts other entries, but what the person said they have stays true.
  MyMoney withFeeDate(Account card, DateTime? startsOn) {
    final before = feeYearOf(card)!;
    final moved = FeeYear._(
      before.fee.copyWith(startsOn: (startsOn,)),
      FeeYear._purchases(this, card.name, before.fee.copyWith(startsOn: (startsOn,))),
      before.charge,
      today,
    );
    FeeTarget keep(FeeTarget target) => target.withCorrection(before.have(target) - moved.seen(target));
    final (target, second) = (moved.fee.target!, moved.fee.second);
    return withFee(
      card.name,
      before.fee.isUnsure
          ? moved.fee
          : moved.fee.copyWith(target: keep(target), second: (second == null ? null : keep(second),)),
    );
  }
}
