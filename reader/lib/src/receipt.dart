/// Finds receipts that say they were paid in cash. No bank writes about cash, so the receipt is all there is.
library;

import 'pieces.dart';
import 'read.dart';

const _amount = '(?:($currencyWord)\\.?\\s*($numberWord)|($numberWord)\\s*($currencyWord))';
RegExp _line(String pattern) => RegExp('^\\s*$pattern\\s*\$', caseSensitive: false, multiLine: true);

/// "Cash: BDT 300", or the amount on the next line. "Uber Cash", "Cashback" and "Cash on delivery" are something else.
final _cashLine = _line('((?:paid (?:in|by|with) )?cash(?: (?:paid|payment|tendered|given))?)\\s*:?\\s*$_amount');
final _totalLine = _line('((?:grand |net |order )?total(?: (?:paid|amount|fare|price|bill))?)\\s*:?\\s*$_amount');
const _onlyCash = r'(cash)\b(?!\s*(?:back|app|card|out|in\b|on delivery))';
final _cashMethod = RegExp(
  '\\b(?:(?:payment|paid) (?:method|mode|type|by|via|with|in)|payment)\\s*:?\\s*$_onlyCash',
  caseSensitive: false,
);
final _paidSentence = RegExp('\\bpaid $_amount (?:in|by|with) $_onlyCash', caseSensitive: false);
final _dateLine = _line(
  r'(?:date(?: & time)?\s*:\s*)?\d{1,4}[-/ ](?:\d{1,2}|[a-z]{3,9})[-/ ,]+\d{2,4}(?:\D{1,4}\d{1,2}:\d\d(?::\d\d)?\s*(?:[ap]m)?)?',
);
final _notPaid = RegExp(r'\brefunded\b|\b(?:was|been|is) cancell?ed\b', caseSensitive: false);

/// What a receipt says about the cash.
class CashReceipt {
  const CashReceipt(this.minor, this.currency, {required this.amount, required this.word, required this.lines});

  final int minor;
  final String currency;

  /// Where the amount and the word "cash" stand.
  final Place amount;
  final Place word;

  /// The only lines worth keeping. The rest of a receipt holds addresses and names.
  final String lines;
}

/// Null when [text] isn't a receipt paid in cash. It must be in the form that `normalise` gives.
CashReceipt? cashReceipt(String text) {
  if (_notPaid.hasMatch(text)) return null;
  final total = _totalLine.allMatches(text).map((m) => _Money(m, 2)).lastOrNull;
  final row = _cashLine.allMatches(text).map((m) => _Money(m, 2)).lastOrNull;
  final sentence = _paidSentence.allMatches(text).map((m) => _Money(m, 1)).firstOrNull;
  // Someone can hand over a bigger note than the total, or pay only a part in cash.
  final paid = switch ((row ?? sentence, total)) {
    (final cash?, final all?) => cash.minor < all.minor || cash.currency != all.currency ? cash : all,
    (final cash?, null) => cash,
    (null, final all?) when _cashMethod.hasMatch(text) => all,
    _ => null,
  };
  if (paid == null || paid.minor == 0 || (row?.minor == 0)) return null;

  final says = (row ?? sentence)?.match ?? _cashMethod.firstMatch(text)!;
  final cashAt = says.start + says[0]!.toLowerCase().indexOf('cash');
  final date = _dateLine.firstMatch(text);
  return CashReceipt(
    paid.minor,
    paid.currency,
    amount: paid.place,
    word: (start: cashAt, end: cashAt + 'cash'.length),
    lines: [
      for (final m in {?total?.match, says, ?date}) m[0]!.trim().replaceAll(RegExp(r'\s+'), ' '),
    ].join('\n'),
  );
}

/// The amount in a match, whose first group is [_group].
class _Money {
  _Money(this.match, this._group);

  final RegExpMatch match;
  final int _group;

  int get minor => toMinor((match[_group + 1] ?? match[_group + 2])!);
  String get currency => currencyCode((match[_group] ?? match[_group + 3])!);

  Place get place {
    final whole = match[0]!;
    final first = match[_group] ?? match[_group + 2]!;
    final last = match[_group + 1] ?? match[_group + 3]!;
    final start = whole.lastIndexOf(first, whole.lastIndexOf(last));
    return (start: match.start + start, end: match.start + whole.lastIndexOf(last) + last.length);
  }
}
