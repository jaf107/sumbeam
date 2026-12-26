import 'days.dart';
import 'taka.dart';

enum InvestmentKind {
  /// A fund or DPS that gets money every month.
  monthly('Monthly', 'You add a bit every month, like a fund or DPS.'),

  /// A farm project, FDR or Sanchayapatra.
  hasEnd('Has an end', 'It ends on a date, like a farm project, FDR or Sanchayapatra.'),
  other('Other', 'Shares, gold or anything else you hold.');

  const InvestmentKind(this.name, this.help);

  final String name;
  final String help;
}

/// Money put aside. It is never part of the total, because it can't be spent today.
class Investment {
  const Investment({
    required this.name,
    required this.kind,
    required this.putIn,
    this.worth,
    this.checkedOn,
    this.monthly,
    this.monthlyDay,
    this.fromAccount,
    this.startedOn,
    this.endsOn,
    this.expected,
    this.endIsRough = false,
    this.payments = const [],
    this.partsBack = 0,
    this.paidOut,
    this.isHalal,
  });

  final String name;
  final InvestmentKind kind;
  final int putIn;

  /// Typed by the person, since no message says it. Null until then.
  final int? worth;
  final DateTime? checkedOn;

  final int? monthly;
  final int? monthlyDay;
  final String? fromAccount;

  final DateTime? startedOn;
  final DateTime? endsOn;

  /// Only the month is known. [endsOn] is then its last day.
  final bool endIsRough;

  /// The payout the person hopes for. Profit only counts once it arrives.
  final int? expected;
  final List<(DateTime, int)> payments;

  /// What came back before the end. It is no longer in [putIn].
  final int partsBack;

  /// Everything that came back, once it is over.
  final int? paidOut;

  /// The person's own decision. Null for not sure.
  final bool? isHalal;

  bool get isFinished => paidOut != null;

  /// What was put in stands in for the worth until the person types it.
  int get value => isFinished ? 0 : worth ?? putIn;
  int get gain => (paidOut ?? value) - putIn;

  /// Something with an end is worth what was put in until it pays out, so nothing is missing there.
  bool get needsWorth => kind != InvestmentKind.hasEnd && worth == null && !isFinished;

  String get detail {
    if (isFinished) return 'You put in ${showTaka(putIn)}';
    if (kind == InvestmentKind.hasEnd) {
      return endsOn == null
          ? 'No end date yet'
          : endIsRough
          ? 'Ends in ${endsOn!.monthName}'
          : 'Ends ${endsOn!.longName}';
    }
    if (worth == null) return 'Add what it’s worth now';
    return '${showTaka(gain.abs())} ${gain < 0 ? 'down' : 'up'}, checked ${checkedOn!.shortName}';
  }

  Investment withWorth(int worth, DateTime today) => _copy(worth: worth, checkedOn: today);
  Investment withPutIn(int putIn) => _copy(putIn: putIn);
  Investment withMonthly(int monthly, {required int date, required String from}) =>
      _copy(monthly: monthly, monthlyDay: date, fromAccount: from);
  Investment payingInto(String account) => _copy(fromAccount: account);

  /// When it ends and what it should pay. Null for "not sure".
  Investment withEnd({required DateTime? endsOn, bool isRough = false, required int? expected}) =>
      _copy(end: (endsOn, isRough), expected: (expected,));

  /// A part came back. The rest is still in.
  Investment withPartBack(int amount) => _copy(
    putIn: putIn - amount,
    expected: (expected == null || expected! <= amount ? null : expected! - amount,),
    partsBack: partsBack + amount,
  );

  Investment withHalal(bool? isHalal) => _copy(isHalal: (isHalal,));

  Investment finishedWith(int amount) => _copy(putIn: putIn + partsBack, paidOut: amount + partsBack);

  /// [end], [expected] and [isHalal] are wrapped in brackets, because null is a value there too.
  Investment _copy({
    int? putIn,
    int? worth,
    DateTime? checkedOn,
    int? monthly,
    int? monthlyDay,
    String? fromAccount,
    (DateTime?, bool)? end,
    (int?,)? expected,
    int? partsBack,
    int? paidOut,
    (bool?,)? isHalal,
  }) => Investment(
    name: name,
    kind: kind,
    putIn: putIn ?? this.putIn,
    worth: worth ?? this.worth,
    checkedOn: checkedOn ?? this.checkedOn,
    monthly: monthly ?? this.monthly,
    monthlyDay: monthlyDay ?? this.monthlyDay,
    fromAccount: fromAccount ?? this.fromAccount,
    startedOn: startedOn,
    endsOn: end == null ? endsOn : end.$1,
    endIsRough: end == null ? endIsRough : end.$2,
    expected: expected == null ? this.expected : expected.$1,
    payments: payments,
    partsBack: partsBack ?? this.partsBack,
    paidOut: paidOut ?? this.paidOut,
    isHalal: isHalal == null ? this.isHalal : isHalal.$1,
  );
}
