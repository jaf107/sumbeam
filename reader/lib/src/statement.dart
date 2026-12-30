part of 'read.dart';

/// What one line of a card statement is (CC18).
enum LineKind { purchase, fee, cardPayment, refund }

/// One line of a card statement: the day, the bank's words and the amount.
class StatementLine {
  const StatementLine(this.on, this.words, this.amount, this.kind);

  factory StatementLine.fromJson(Map<String, Object?> json) => StatementLine(
    DateTime.parse(json['on']! as String),
    json['words']! as String,
    Money.fromJson(json['amount']! as Map<String, Object?>),
    LineKind.values.byName(json['kind']! as String),
  );

  /// A day in Dhaka.
  final DateTime on;
  final String words;
  final Money amount;
  final LineKind kind;

  Map<String, Object?> toJson() => {'on': dayText(on), 'words': words, 'amount': amount.toJson(), 'kind': kind.name};
}

// A line starts with the day, may have a second day (when the bank booked it), and ends with an amount in cents.
final _dayWord =
    r'(?:\d{1,2}[-/ ][A-Za-z]{3}[a-z]*[-/ ,]+(?:\d{4}|\d\d)|20\d\d-\d\d-\d\d|\d{1,2}[-/]\d{1,2}[-/](?:\d{4}|\d\d))';
final _line = _anyCase(
  '^\\s*($_dayWord)\\s+(?:$_dayWord\\s+)?(.*?\\S)\\s+(-)?($currencyWord)?\\s*(\\d[\\d,]*\\.\\d\\d)\\s*(CR|DR|-)?\\s*\$',
);
// Starts like a dated line and ends with an amount, so it should have been read.
final _looksLikeLine = RegExp(r'^\s*\d{1,4}[-/ ]\S.*\d\.\d\d\s*\S{0,2}\s*$');
final _paymentWords = _anyCase(r'payment|thank you|received|\bpaid\b');
final _feeWords = _anyCase(r'\bfees?\b|charge|interest|\bvat\b|excise|\btax\b|duty');
final _balanceWords = _anyCase(r'balance|\btotal\b');

/// The lines of a statement's text. [whole] is false when a line that looks dated couldn't be read, so nothing may be
/// said about an entry missing from it.
({List<StatementLine> lines, bool whole}) statementLines(String text, DateTime receivedAt) {
  final stated = _statedCurrency.firstMatch(text)?[1]?.toUpperCase();
  final lines = <StatementLine>[];
  var whole = true;
  for (final row in text.split('\n')) {
    final m = _line.firstMatch(row);
    if (m == null) {
      if (_looksLikeLine.hasMatch(row) && !_balanceWords.hasMatch(row)) whole = false;
      continue;
    }
    final words = m[2]!.replaceAll(RegExp(r'\s+'), ' ');
    if (_balanceWords.hasMatch(words)) continue;
    final day = _findDate(m[1]!, receivedAt);
    if (day == null) {
      whole = false;
      continue;
    }
    final isCredit = m[3] != null || m[6] == '-' || m[6]?.toUpperCase() == 'CR';
    final kind = isCredit
        ? (_paymentWords.hasMatch(words) ? LineKind.cardPayment : LineKind.refund)
        : (_feeWords.hasMatch(words) ? LineKind.fee : LineKind.purchase);
    final currency = m[4] == null ? stated ?? _home : currencyCode(m[4]!);
    final dhaka = day.$1.add(const Duration(minutes: _dhakaOffsetMinutes));
    lines.add(
      StatementLine(DateTime.utc(dhaka.year, dhaka.month, dhaka.day), words, Money(toMinor(m[5]!), currency), kind),
    );
  }
  return (lines: lines, whole: whole);
}
