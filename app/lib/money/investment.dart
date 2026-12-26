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
    this.payments = const [],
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

  /// The payout the person hopes for. Profit only counts once it arrives.
  final int? expected;
  final List<(DateTime, int)> payments;

  /// What was put in stands in for the worth until the person types it.
  int get value => worth ?? putIn;
  int get gain => value - putIn;

  /// Something with an end is worth what was put in until it pays out, so nothing is missing there.
  bool get needsWorth => kind != InvestmentKind.hasEnd && worth == null;

  String get detail {
    if (kind == InvestmentKind.hasEnd) return endsOn == null ? 'No end date yet' : 'Ends ${endsOn!.longName}';
    if (worth == null) return 'Add what it’s worth now';
    return '${showTaka(gain.abs())} ${gain < 0 ? 'down' : 'up'}, checked ${checkedOn!.shortName}';
  }

  Investment withWorth(int worth, DateTime today) => Investment(
    name: name,
    kind: kind,
    putIn: putIn,
    worth: worth,
    checkedOn: today,
    monthly: monthly,
    monthlyDay: monthlyDay,
    fromAccount: fromAccount,
    startedOn: startedOn,
    endsOn: endsOn,
    expected: expected,
    payments: payments,
  );
}
