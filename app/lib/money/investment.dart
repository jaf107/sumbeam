import 'days.dart';
import 'entry.dart';
import 'expected.dart';
import 'taka.dart';

enum InvestmentKind {
  /// A fund or DPS that gets money every month.
  monthly('Monthly', 'You add a bit every month, like a fund or DPS.'),

  /// A farm project, FDR or Sanchayapatra.
  hasEnd('Has an end', 'It ends on a date, like a farm project, FDR or Sanchayapatra.'),

  /// Taken from the salary before it reaches the bank, so no message shows it.
  providentFund('PF', 'Taken from your salary before it reaches you.'),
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
    required int putIn,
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
    this.stoppedOn,
    this.fromSalary = const [],
  }) : _typedPutIn = putIn;

  final String name;
  final InvestmentKind kind;

  /// What the person typed or the server keeps. A provident fund's months since then come on top.
  final int _typedPutIn;
  int get putIn => _typedPutIn + fromSalary.fold(0, (sum, month) => sum + month.$2);

  /// What is saved: never the months the app works out.
  int get savedPutIn => _typedPutIn;

  /// A provident fund: the month the person left the job. Nothing is added after it.
  final DateTime? stoppedOn;

  /// A provident fund: the months added since the month in [startedOn], the newest first. Worked out when the money is
  /// read, never saved, so every device gets the same.
  final List<(DateTime, int)> fromSalary;

  bool get isProvidentFund => kind == InvestmentKind.providentFund;

  /// With no day, a provident fund goes with each salary that arrived.
  bool get followsSalary => isProvidentFund && monthlyDay == null;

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

  /// A provident fund: what the last statement says, as of the end of [month], and what goes in each month.
  Investment withStatement(int putIn, DateTime month, {required int monthly, int? day}) => Investment(
    name: name,
    kind: kind,
    putIn: putIn,
    startedOn: DateTime.utc(month.year, month.month),
    monthly: monthly,
    monthlyDay: day,
    isHalal: isHalal,
  );

  /// A new monthly amount, from this month on. The months before keep what they added.
  Investment withFundMonthly(int monthly, int? day, DateTime today) => _copy(
    typed: putIn,
    fromSalary: const [],
    startedOn: DateTime.utc(today.year, today.month),
    monthly: monthly,
    day: (day,),
  );

  /// The person left the job. What is in stays.
  Investment stoppedAdding(DateTime today) => _copy(stopped: (today,));

  /// The months of a provident fund after [startedOn], up to [today] or [stoppedOn]. With a day, every month on that day.
  /// Following the salary, each month a salary arrived; a month it didn't come adds nothing.
  Investment withMonthsAdded(List<Entry> entries, DateTime today) {
    final (amount, from) = (monthly, startedOn);
    if (!isProvidentFund || amount == null || from == null) return this;
    final last = stoppedOn ?? today;
    final after = DateTime.utc(from.year, from.month + 1);
    bool counts(DateTime day) => !day.isBefore(after) && !day.isAfter(last);
    final days = <DateTime>[];
    if (monthlyDay case final date?) {
      for (var month = after; !month.isAfter(last); month = DateTime.utc(month.year, month.month + 1)) {
        final day = DateTime.utc(
          month.year,
          month.month,
          date.clamp(1, DateTime.utc(month.year, month.month + 1, 0).day),
        );
        if (counts(day)) days.add(day);
      }
    } else {
      final months = <(int, int)>{};
      for (final e in [...entries]..sort((a, b) => a.day.compareTo(b.day))) {
        if (e.kind == EntryKind.income &&
            e.name == Expected.salary &&
            counts(e.day) &&
            months.add((e.day.year, e.day.month))) {
          days.add(e.day);
        }
      }
    }
    return _copy(fromSalary: [for (final day in days.reversed) (day, amount)]);
  }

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
    (DateTime?,)? stopped,
    List<(DateTime, int)>? fromSalary,
    int? typed,
    DateTime? startedOn,
    (int?,)? day,
  }) => Investment(
    name: name,
    kind: kind,
    // [putIn] is the whole amount, as the screens show it. The months on top stay apart.
    putIn: typed ?? (putIn == null ? _typedPutIn : putIn - this.putIn + _typedPutIn),
    worth: worth ?? this.worth,
    checkedOn: checkedOn ?? this.checkedOn,
    monthly: monthly ?? this.monthly,
    monthlyDay: day == null ? monthlyDay ?? this.monthlyDay : day.$1,
    fromAccount: fromAccount ?? this.fromAccount,
    startedOn: startedOn ?? this.startedOn,
    endsOn: end == null ? endsOn : end.$1,
    endIsRough: end == null ? endIsRough : end.$2,
    expected: expected == null ? this.expected : expected.$1,
    payments: payments,
    partsBack: partsBack ?? this.partsBack,
    paidOut: paidOut ?? this.paidOut,
    isHalal: isHalal == null ? this.isHalal : isHalal.$1,
    stoppedOn: stopped == null ? stoppedOn : stopped.$1,
    fromSalary: fromSalary ?? this.fromSalary,
  );
}
