/// Reads one message without any bank-specific template.
/// Anything uncertain is reported in `doubts` instead of being guessed.
library;

import 'dart:math';

import 'package:unorm_dart/unorm_dart.dart' as unorm;

import 'email.dart';
import 'names.dart';
import 'pieces.dart';
import 'receipt.dart';
import 'types.dart';

part 'statement.dart';

/// Raise this when the rules change, so messages whose text is still kept are read again.
const readerVersion = 16;

const _home = 'BDT';
const _dhakaOffsetMinutes = 6 * 60;

const currencyWord = r'(?:BDT|TK|Taka|US\$|USD|EUR|GBP|INR|SAR|AED|SGD|MYR|৳|টাকা|\$|€|£)';
// Up to 15 digits and commas. Anything longer is an account number or nonsense, never an amount.
const numberWord = r'(?<!\d)(?<!\d,)\d[\d,]{0,14}(?![\d,]*\d)(?:\.\d+)?';
const _currencyCodes = {
  'TK': 'BDT',
  'TAKA': 'BDT',
  '৳': 'BDT',
  'টাকা': 'BDT',
  r'$': 'USD',
  r'US$': 'USD',
  '€': 'EUR',
  '£': 'GBP',
};

RegExp _anyCase(String pattern) => RegExp(pattern, caseSensitive: false);

enum _Role { amount, balance, fee, due }

final _roleWords = {
  _Role.balance: _anyCase(r'balance|available|\bbal\b|\blimit\b|ব্যালেন্স|স্থিতি'),
  _Role.fee: _anyCase(r'\bfee\b|\bcharges?\b|\bvat\b|\btips\b|ফি'),
  _Role.due: _anyCase(r'\bdue\b|outstanding|\bbill -|minimum|\bmin\b|statement'),
};

/// Money owed, not money the person has. A debit card spends from a bank account, so it is no account of its own.
/// "Account/Card Number" is a form's wording and says nothing.
final _creditCard = _anyCase(r'(?<!debit |account/)\bcard\b[^\n]{0,40}?[*x]{2,}(\d{3,})');
final _footer = _anyCase(
  r'\n[^\S\n]*(?:best regards|sincerely|regards,|for any queries|for queries|if you did not|if you have any observation|stay alert|processing time)[\s\S]*$',
);
final _label = _anyCase(
  r'^(?:from |to |transfer |transaction |beneficiary )?[a-z/ &]*(?:amount|currency|number|name|type|status|date & time|date|balance|fee)$',
);

String currencyCode(String text) => _currencyCodes[text.toUpperCase()] ?? text.toUpperCase();

/// "1,00,000.50" -> 10000050 without going through a decimal.
int toMinor(String text) {
  final parts = text.replaceAll(',', '').split('.');
  final fraction = '${parts.length > 1 ? parts[1] : ''}00';
  return int.parse(parts[0]) * 100 + int.parse(fraction.substring(0, 2));
}

/// Turns tables and "label on one line, value on the next" layouts into "label: value" lines.
String normalise(String raw) {
  const bengaliZero = 0x09e6;
  final text = unorm
      .nfkc(raw)
      .replaceAllMapped(RegExp('[০-৯]'), (m) => '${m[0]!.codeUnitAt(0) - bengaliZero}')
      .replaceAll('&amp;', '&')
      .replaceAll(_anyCase(r'&[a-z]+;|&#\d+;'), ' ')
      .replaceAllMapped(RegExp(r'\*(?=[A-Za-z ])([^*\n|]+)\*'), (m) => m[1]!);

  final lines = <String>[];
  for (final raw in text.split(RegExp(r'\r?\n'))) {
    final line = _tableRowToLine(raw.trim());
    if (line.isNotEmpty) lines.add(line);
  }

  final joined = <String>[];
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    final next = i + 1 < lines.length ? lines[i + 1] : null;
    if (next != null && next.length < 60 && _label.hasMatch(line) && !_label.hasMatch(next)) {
      joined.add('$line: $next');
      i++;
    } else {
      joined.add(line);
    }
  }
  return joined.join('\n');
}

String _tableRowToLine(String line) {
  if (!line.startsWith('|')) return line;
  final cells = line
      .split('|')
      .map((cell) => cell.replaceAll(RegExp(r'^\s*\*?|\*?\s*$'), '').replaceFirst(RegExp(r'[\s:]+$'), '').trim())
      .where((cell) => cell.isNotEmpty)
      .toList();
  if (cells.isEmpty) return '';
  return cells.length == 1 ? cells.first : '${cells.first}: ${cells.skip(1).join(' ')}';
}

/// The role word closest to the number decides what the number is.
_Role _roleOf(String context) {
  var best = _Role.amount;
  var at = -1;
  _roleWords.forEach((role, words) {
    for (final m in words.allMatches(context)) {
      if (m.start > at) {
        best = role;
        at = m.start;
      }
    }
  });
  return best;
}

class _Found {
  _Found(this.role, this.minor, this.currency, this.place, {this.named = true});

  final _Role role;
  final int minor;
  final String? currency;
  final Place place;

  /// The message wrote the currency next to the amount. A bare balance is taken as taka, which may be wrong.
  final bool named;

  Money get money => Money(minor, currency ?? _home);
}

final _statedCurrency = _anyCase(r'currency(?: code)?\s*:\s*([A-Z]{3})\b');
final _moneyRow = RegExp(
  '^\\s*([A-Za-z][A-Za-z ()/0-9]*?)\\s*:\\s*($currencyWord)?\\.?\\s*($numberWord)\\s*(?:\\((?:debit|credit)\\))?\$',
  caseSensitive: false,
  multiLine: true,
);
final _moneyLabel = _anyCase('amount|balance|fee|limit|due');
final _moneyInSentence = _anyCase(
  '(?<![A-Za-z])($currencyWord)\\.?\\s*($numberWord)|($numberWord)\\s*($currencyWord)(?![A-Za-z])',
);
final _sentenceEnd = _anyCase(r'(?<=[a-z0-9)])\.\s+|[;!]');

List<_Found> _findMoney(String text, Flat flatText) {
  final flat = flatText.words;
  final stated = _statedCurrency.firstMatch(text)?[1]?.toUpperCase();
  final rows = <_Found>[];
  for (final m in _moneyRow.allMatches(text)) {
    final label = m[1]!;
    if (!_moneyLabel.hasMatch(label)) continue;
    final role = _roleOf(label);
    final written = m[2];
    // A bare balance is in home currency even when the purchase was foreign.
    final currency = written != null
        ? currencyCode(written)
        : role == _Role.balance
        ? _home
        : stated;
    rows.add(_Found(role, toMinor(m[3]!), currency, afterLabel(m), named: written != null));
  }
  if (rows.any((r) => r.role == _Role.amount)) return rows;

  final found = <_Found>[];
  var last = 0;
  for (final m in _moneyInSentence.allMatches(flat)) {
    final sentence = flat.substring(last, m.start).split(_sentenceEnd).last;
    found.add(
      _Found(
        _roleOf(sentence),
        toMinor((m[2] ?? m[3])!),
        currencyCode((m[1] ?? m[4])!),
        flatText.place(m.start, m.end),
      ),
    );
    last = m.end;
  }
  return found;
}

const _months = ['jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec'];
const _clock = r'(?:\D{1,4}(\d{1,2}):(\d\d)(?::(\d\d))?\s*([AP]M)?)?';
final _yearFirst = _anyCase('\\b(20\\d\\d)-(\\d\\d)-(\\d\\d)$_clock');
final _monthName = _anyCase('\\b(\\d{1,2})[-/ ]([A-Za-z]{3})[a-z]*[-/ ,]+(\\d{4}|\\d\\d)\\b$_clock');
final _numbersOnly = _anyCase('(?<![\\d-/])(\\d{1,2})[-/](\\d{1,2})[-/](\\d{4}|\\d\\d)\\b$_clock');

/// Banks mix day-first, month-first and year-first dates, so the reading closest to the arrival time wins.
DateTime? findDate(String flat, DateTime receivedAt) => _findDate(flat, receivedAt)?.$1;

/// With [first], the date written first wins, not the one closest to [receivedAt].
(DateTime, RegExpMatch)? _findDate(String flat, DateTime receivedAt, {bool first = false}) {
  final seen = <(DateTime, RegExpMatch)>[];

  // The clock always sits in groups 4 to 7: hour, minute, second and AM or PM.
  void add(int year, int month, int day, RegExpMatch m) {
    if (month < 1 || month > 12 || day < 1 || day > 31) return;
    var hour = int.parse(m[4] ?? '0');
    final half = m[7]?.toUpperCase();
    if (half == 'PM' && hour < 12) hour += 12;
    if (half == 'AM' && hour == 12) hour = 0;
    final minute = int.parse(m[5] ?? '0') - _dhakaOffsetMinutes;
    seen.add((DateTime.utc(year < 100 ? 2000 + year : year, month, day, hour, minute, int.parse(m[6] ?? '0')), m));
  }

  for (final m in _yearFirst.allMatches(flat)) {
    add(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!), m);
  }
  for (final m in _monthName.allMatches(flat)) {
    add(int.parse(m[3]!), _months.indexOf(m[2]!.toLowerCase()) + 1, int.parse(m[1]!), m);
  }
  for (final m in _numbersOnly.allMatches(flat)) {
    final (a, b, c) = (int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
    add(c, b, a, m);
    add(c, a, b, m);
    if (m[1]!.length == 2 && c < 32) add(a, b, c, m);
  }

  (DateTime, RegExpMatch)? closest;
  for (final one in seen) {
    if (closest == null ||
        (first
            ? one.$2.start < closest.$2.start
            : one.$1.difference(receivedAt).abs() < closest.$1.difference(receivedAt).abs())) {
      closest = one;
    }
  }
  return closest;
}

const _maskedNumber = r'[\dXx][\dXx-]*[*X]{2,}[\dXx*-]*?\d{3,4}|[*Xx]{2,}-?\d{3,4}';
const _fullNumber = r'\d[\d-]{8,}\d';
final _accountNumber = RegExp('(?<![\\w*])(?:$_maskedNumber|$_fullNumber)(?!\\d)');
final _accountWordBefore = _anyCase(r'(?:a\/c|account|\bac\b|card|হিসাব|অ্যাকাউন্ট|একাউন্ট|কার্ড)[^.;।]{0,34}$');
final _fromBefore = _anyCase(r'\bfrom\b[^.;]*$');
final _sideWord = _anyCase(r'\b(from|to|debited|using|your)\b');

/// The last digits of the accounts on each side, and where they stand.
({String? from, String? to, List<RegExpMatch> found}) _findTails(String flat, Direction direction) {
  String? from;
  String? to;
  RegExpMatch? fromAt;
  RegExpMatch? toAt;
  // A longer ending says more, so "1111" replaces "111".
  String longer(String? now, String tail) =>
      now == null || (tail.length > now.length && tail.endsWith(now)) ? tail : now;

  for (final m in _accountNumber.allMatches(flat)) {
    final before = flat.substring(m.start > 45 ? m.start - 45 : 0, m.start);
    final named = _accountWordBefore.hasMatch(before) || _fromBefore.hasMatch(before);
    if (!named) continue; // a phone number, bill number or reference

    final digits = RegExp(r'\d+$').firstMatch(m[0]!)![0]!;
    final tail = digits.length > 4 ? digits.substring(digits.length - 4) : digits;
    final words = [for (final w in _sideWord.allMatches(before)) w[1]!.toLowerCase()];
    if (words.isNotEmpty && words.last == 'your') words.removeLast();
    final cue = words.isEmpty ? null : words.last;

    final isFrom = cue == 'from' || (cue != 'to' && direction == Direction.moneyOut);
    if (isFrom) {
      final next = longer(from, tail);
      if (next != from) fromAt = m;
      from = next;
    } else {
      final next = longer(to, tail);
      if (next != to) toAt = m;
      to = next;
    }
  }
  return (from: from, to: to, found: [?fromAt, ?toAt]);
}

final _merchantRow = RegExp(r'^\s*merchant name\s*:\s*(.+)$', caseSensitive: false, multiLine: true);
final _partyPatterns = [
  RegExp(r'\bat (?!\d)(.+?) on \d'),
  RegExp(r'\bfrom (01\d{9})'),
  RegExp(r'\bfrom (?!your\b|A\/C|any\b|account)([A-Z][^.]+?)(?: PLC)?\.'),
  RegExp(r'\bto (?!your\b|A\/C|Card\b|avail|account)([A-Z0-9][^.]*?) (?:is\b|successful|on \d)'),
  RegExp(r'\bat ([A-Z][^.]+?)\.'),
  // Bangla puts the name before its ending: "300 টাকা SAMPLE SHOP এ", "01700000000 নম্বরে".
  RegExp(r'টাকা ([A-Z][A-Za-z0-9&.\x27 -]*?) ?-?(?:এ|কে) '),
  RegExp(r'(01\d{9}) (?:নম্বরে|নম্বর থেকে)'),
];

/// The shop or person, and the words it was read from.
(String, Place)? _findParty(String text, Flat flat, Kind kind) {
  final row = _merchantRow.firstMatch(text);
  final merchant = row?[1]?.trim();
  if (row != null && merchant != null && merchant.isNotEmpty) {
    // On a bill payment this only says "PAYMENT" or names the bank's card office.
    return kind == Kind.cardPayment ? null : (shopName(merchant), afterLabel(row));
  }
  if (_noteRow.firstMatch(text) case final row?) {
    if (personIn(row[0]!) case final m?) {
      final start = row.start + m.start + m[0]!.lastIndexOf(m[1]!);
      return (m[1]!, (start: start, end: start + m[1]!.length));
    }
  }
  for (final pattern in _partyPatterns) {
    final m = pattern.firstMatch(flat.words);
    final hit = m?[1]?.trim();
    if (m == null || hit == null || hit.isEmpty) continue;
    final start = m.start + m[0]!.indexOf(hit);
    return (kind == Kind.spend ? shopName(hit) : hit, flat.place(start, start + hit.length));
  }
  return null;
}

final _noteRow = RegExp(
  r'^\s*(?:remarks?|narration|note|purpose|reason)\s*:\s*(.+)$',
  caseSensitive: false,
  multiLine: true,
);

/// Words in a remark that name an account, a bank or an app, not a purpose.
final _notPurpose = _anyCase(r'a/c|[*X]{2,}\d|\bbank\b|\bltd\b|\bplc\b|^\s*[a-z]+(?:\.[a-z]+)+\s*$');

String? _findNote(String text) {
  final row = _noteRow.firstMatch(text)?[1];
  if (row == null) return null;
  // Long numbers and ids are other people's accounts or references, which are not worth keeping here.
  String clean(String part) => part
      .replaceAll(RegExp(r'(?:\b\w+:)?[A-Za-z]{0,3}\d[\d-]{4,}'), ' ')
      .replaceAllMapped(RegExp(r'\s+([,/])'), (m) => m[1]!)
      .replaceAll(RegExp(r'\s{2,}'), ' ')
      .replaceAll(RegExp(r'^[\s,/;:]+|[\s,/;:]+$'), '');
  // "APP Trans, From A/C NO. ***5244 TO: A/C:***1454, NAME, SAMPLE BANK LTD., BRANCH, due": only the purpose at the end
  // helps. ponytail: the last part that names no account, bank or app, so a remark with no purpose keeps the branch.
  final note = _notPurpose.hasMatch(row)
      ? row.split(',').map(clean).lastWhere((p) => p.isNotEmpty && !_notPurpose.hasMatch(p), orElse: () => '')
      : clean(row);
  return note.isEmpty ? null : note;
}

final _filler = _anyCase(r'^(?:(?:other|another|any|unknown|third[- ]party) banks?\b|(?:n/?a|none|unknown|others?)$)');

/// The person who paid cash in: "deposited by SAMPLE PERSON", "Depositor: SAMPLE PERSON".
final _depositor = RegExp(
  r"\b(?:by|depositor(?: name)?\s*:)\s*(?!(?:BDT|TK|Taka|cash)\b)([A-Z][A-Za-z.' ]{2,40}?)\s*(?:[.,;|]|\bon \d|$)",
  caseSensitive: false,
);
final _cashDeposit = _anyCase(r'cash deposit|deposited in cash|cash (?:has been |was )?deposited|নগদ জমা');

/// A payment service's receipt to the person who paid: "We have received your payment". The bank's own words about a
/// credit card bill are left alone.
final _youPaid = _anyCase(
  r'received your payment|your payment (?:of [^.\n]{0,40}?)?(?:has been |was |is )?(?:received|successful|completed)|thank you for your payment',
);
final _qr = _anyCase(r'\b[a-z]?qr\b|scan to pay');
final _creditWord = _anyCase(
  r'\bcredit(?:ed)?\b(?! ?card)|\breceived\b|\bdeposit(?:ed)?\b|\badd money\b|জমা|ক্যাশ ইন|রিসিভ|গ্রহণ করেছেন|পেয়েছেন',
);
final _debitWord = _anyCase(
  r'\bdebit(?:ed)?\b(?! ?card)|transacted|purchase|\bspent\b|\bpaid\b|charged|used at|payment|transaction was made|transferred|transfer|cash ?out|withdraw|\bsent\b|send money|পেমেন্ট|খরচ|উত্তোলন|সেন্ড মানি|ক্যাশ আউট|ট্রান্সফার|পাঠানো',
);
final _exactDebitWord = _anyCase(r'\bdebit(?:ed)?\b(?! ?card)');
final _toCard = _anyCase(
  r'credited to (?:your [\w ]*credit )?card|payment was made for your credit card|transaction type: payment\b',
);
final _cashWord = _anyCase(r'\batm\b|cash ?out|withdraw|উত্তোলন|ক্যাশ আউট');
final _transferWord = _anyCase(
  r'transfer|\beft\b|beftn|npsb|send money|\bsent\b|ibanking|trust money|সেন্ড মানি|ট্রান্সফার|পাঠানো',
);

/// What the message is about, and the words that say so.
(Kind, Direction, RegExpMatch)? _classify(String flat) {
  if (_anyCase(r'\w*(?:revers|refund)\w*').firstMatch(flat) case final m?) return (Kind.refund, Direction.moneyIn, m);
  if (_toCard.firstMatch(flat) case final m?) {
    final leftABank = _anyCase(r'\bdebited\b').hasMatch(flat);
    return (Kind.cardPayment, leftABank ? Direction.moneyOut : Direction.moneyIn, m);
  }
  if (_youPaid.firstMatch(flat) case final m? when !_anyCase(r'credit card').hasMatch(flat)) {
    return (Kind.spend, Direction.moneyOut, m);
  }

  final credit = _creditWord.firstMatch(flat);
  final debit = _debitWord.firstMatch(flat);

  // "Payment received" and "TRANSFER Txn ... CREDIT" are both money in, so an explicit credit word beats a generic one.
  final exactDebit = flat.indexOf(_exactDebitWord);
  final transfer = _transferWord.firstMatch(flat);
  if (credit != null && (exactDebit < 0 || credit.start < exactDebit)) {
    return (transfer == null ? Kind.moneyIn : Kind.transferIn, Direction.moneyIn, credit);
  }
  if (debit == null) return null;

  if (_cashWord.firstMatch(flat) case final m?) return (Kind.cashWithdrawal, Direction.moneyOut, m);
  // Paying a shop by QR is spending, even though banks file it under transfers.
  if (_qr.firstMatch(flat) case final m?) return (Kind.spend, Direction.moneyOut, m);
  return transfer == null ? (Kind.spend, Direction.moneyOut, debit) : (Kind.transferOut, Direction.moneyOut, transfer);
}

/// "OTP is 1234", "1234 is your code", "use 1234 as OTP", and the same with the payment named in between: "Your OTP for
/// Tk 500 at a shop is 1234". An amount such as 5000.00 is never taken for a code.
final _loginCode = _anyCase(
  r'\b(?:otp|pin|password|code)\b\W{0,3}(?:is|:)?\W{0,3}\d{4,8}\b(?![.,]\d)'
  r'|\b(?:otp|one[- ]time (?:password|pin|code)|(?:verification|security|login) code|passcode)\b[^\n]{0,160}?(?:\bis|:)\W{0,3}\d{4,8}\b(?![.,]\d)'
  r'|\b\d{4,8} (?:is|as) (?:your|the|an?|otp|pin|code)\b'
  r'|(?:ওটিপি|ও টি পি|পিন|কোড)[^\n।]{0,80}?(?<![\d.,])\d{4,8}(?![\d]|[.,]\d)',
);
final _declined = _anyCase(r'declined|\bfailed\b|unsuccessful|insufficient');
final _billWords = _anyCase(r'\bbill - total|minimum due');

/// The copy of a form the person filled in, which can repeat any amount and balance they typed.
final _formReply = _anyCase(
  r"thanks for filling (?:out|in)\b|here[’']?s what (?:was|we) received|your response has been recorded|we(?:'ve| have)? received your (?:response|submission)|google forms",
);
final _offerWords = _anyCase(r'cashback|\boffer\b|discount|\bup to\b|\bwin\b');
final _maskedAccount = _anyCase(r'[*X]{2,}-?\d{3,4}\b');
final _merchantLine = RegExp(r'^\s*merchant', caseSensitive: false, multiLine: true);
final _reference = _anyCase(r'(?:TrxID|Txn ?ID|TrnUniqueId|Ref(?:erence)?(?: (?:No|Number))?)\W+([A-Z0-9]{6,})');

ReadResult read(String wholeMessage, DateTime receivedAt) => _read(wholeMessage, receivedAt, (_, _, {says}) {});

/// The message in a readable form, with the pieces of it that decided how it was read.
MarkedText explain(String wholeMessage, DateTime receivedAt) {
  final full = normalise(cleanText(wholeMessage));
  final pieces = <Piece>[];
  _read(wholeMessage, receivedAt, (what, place, {says}) {
    final (:start, :end) = place;
    // Two may stand on the same words, such as one account that money leaves and reaches. The first one counts.
    if (pieces.any((p) => start < p.end && p.start < end)) return;
    pieces.add(Piece(what, full.substring(start, end), start, end, says: says));
  });
  return MarkedText(full, pieces..sort((a, b) => a.start.compareTo(b.start)));
}

ReadResult _read(String wholeMessage, DateTime receivedAt, Use whole) {
  final message = cleanText(wholeMessage);
  final full = normalise(message);
  // Bank footers mention OTPs and phone numbers, so they are cut before anything is judged.
  final text = normalise(message.replaceFirst(_footer, ''));
  final flatText = Flat(text);
  final flat = flatText.words;
  // Cutting the footer can change the last line, and then nothing after that point can be shown.
  void use(PieceKind what, Place place, {Kind? says}) {
    if (place.end <= full.length && full.substring(0, place.end) == text.substring(0, place.end)) {
      whole(what, place, says: says);
    }
  }

  if (_loginCode.hasMatch(full)) return const Ignored('code');
  if (_formReply.hasMatch(flat)) return const Ignored('form');
  if (_declined.hasMatch(flat)) return const Ignored('declined');

  // A message about an account or card comes from a bank, and is read as that. A shop's phone number is no account.
  if (_findTails(flat, Direction.moneyOut).found.isEmpty) {
    if (cashReceipt(text) case final receipt?) return _readCash(receipt, flat, receivedAt, use);
  }

  final money = _findMoney(text, flatText);
  _Found? first(_Role role) => money.where((m) => m.role == role).firstOrNull;
  final amount = first(_Role.amount);
  final balance = first(_Role.balance);
  if (first(_Role.due) != null || _billWords.hasMatch(flat)) {
    return _readBill(flatText, receivedAt, use) ?? const Ignored('bill');
  }
  if (amount == null) return const Ignored('no_amount');
  if (amount.minor == 0) {
    // A shop checking a card charges 0. If the message holds another amount too, a person should look.
    final others = money.any((m) => m.role == _Role.amount && m.minor > 0);
    return others ? const Unclear('The first amount is zero, but there is another.') : const Ignored('no_amount');
  }
  if (_offerWords.hasMatch(flat) && !_maskedAccount.hasMatch(flat) && balance == null) {
    return const Ignored('promotion');
  }

  use(PieceKind.amount, amount.place);
  if (balance != null) use(PieceKind.balance, balance.place);
  final type = _classify(flat);
  if (type == null) return const Unclear('No word says whether money came in or went out.');
  var (kind, direction, kindWord) = type;

  final tails = _findTails(flat, direction);
  // A payment names an account or card, a transaction number or a balance. A newsletter or a price list can say
  // "received" next to an amount, but shows none of them.
  // A shop that gives money back inside its own app names an order, not an account. It may cancel a purchase.
  final shopRefund = kind == Kind.refund && _orderNumber.hasMatch(flat);
  if (tails.found.isEmpty && balance == null && !_reference.hasMatch(flat) && !shopRefund) {
    return const Ignored('no_account');
  }
  // Money that goes from one account to another is a transfer, even if the message never says so.
  final twoAccounts = tails.from != null && tails.to != null;
  if (kind == Kind.spend && twoAccounts && !_qr.hasMatch(flat) && !_merchantLine.hasMatch(text)) {
    kind = Kind.transferOut;
  }

  final fromCash = direction == Direction.moneyIn && _cashDeposit.hasMatch(flat);
  var (party, partyPlace) = _findParty(text, flatText, kind) ?? (null, null);
  if (fromCash && party == null) {
    if (_depositor.firstMatch(flat) case final m?) {
      final start = m.start + m[0]!.lastIndexOf(m[1]!);
      (party, partyPlace) = (m[1]!, flatText.place(start, start + m[1]!.length));
    }
  }
  // A bank writes "OTHER BANK" where it doesn't know who sent the money. That names nobody.
  if (party != null && _filler.hasMatch(party)) (party, partyPlace) = (null, null);
  final note = _findNote(text);
  final date = _findDate(flat, receivedAt);
  final card = _cardWord(flat, direction == Direction.moneyOut ? tails.from : tails.to);
  if (partyPlace != null) use(PieceKind.shop, partyPlace);
  for (final m in tails.found) {
    use(PieceKind.account, flatText.place(m.start, m.end));
  }
  if (date != null) use(PieceKind.date, flatText.place(date.$2.start, date.$2.end));
  use(PieceKind.kind, flatText.place(kindWord.start, kindWord.end), says: kind);
  // Only the word, because the digits after it are the account.
  if (card != null) use(PieceKind.card, flatText.place(card.start, card.start + 'card'.length));
  return Understood(
    Reading(
      kind: kind,
      direction: direction,
      amount: amount.money,
      balance: balance?.money,
      balanceNamed: balance?.named ?? false,
      fee: money.where((m) => m.role == _Role.fee && m.minor > 0).firstOrNull?.money,
      fromTail: tails.from,
      toTail: tails.to,
      party: party,
      note: note,
      printedAt: date?.$1,
      ref: _reference.firstMatch(flat)?[1],
      isCard: card != null,
      fromCash: fromCash,
      doubts: [
        if (amount.currency == null) 'No currency was stated.',
        if (kind == Kind.spend && party == null && note == null) 'No shop or person was named.',
      ],
    ),
  );
}

const _billMoney = '[^\\d.;]{0,24}?($currencyWord)?\\.?\\s*($numberWord)';
final _billTotal = _anyCase(
  '(?:total (?:amount )?(?:due|outstanding|payable)|(?:statement|closing) balance|bill - total|amount due)$_billMoney',
);
final _billMinimum = _anyCase('\\bmin(?:imum)?\\.? (?:amount )?(?:due|payment|payable)?$_billMoney');
// A statement writes the card's number in four groups, such as "4111 XXXX XXXX 1234".
final _billCard = _anyCase('\\bcard\\b[^.;\\d]{0,30}?((?:[\\dXx*]{4}[ -]){3}\\d{4}|$_maskedNumber|\\b\\d{4}\\b)');
final _dueDate = _anyCase(r'(?:payment )?due (?:date|on|by)|pay(?:ment)? by|last date of payment');

/// A card's bill. Without the card's digits or the total it can't be kept, and the person types it as before.
Bill? _readBill(Flat flatText, DateTime receivedAt, Use use) {
  final flat = flatText.words;
  final card = _billCard.firstMatch(flat);
  final total = _billTotal.firstMatch(flat);
  if (card == null || total == null) return null;
  final stated = _statedCurrency.firstMatch(flat)?[1]?.toUpperCase();
  Money money(RegExpMatch m) => Money(toMinor(m[2]!), m[1] == null ? stated ?? _home : currencyCode(m[1]!));
  final minimum = _billMinimum.firstMatch(flat);
  // The due date is the first date after the words that name it. Dates are kept as days in Dhaka.
  final dueWords = _dueDate.firstMatch(flat);
  final due = dueWords == null
      ? null
      : _findDate(flat.substring(dueWords.end, min(flat.length, dueWords.end + 40)), receivedAt, first: true);
  DateTime day(DateTime at) {
    final dhaka = at.add(const Duration(minutes: _dhakaOffsetMinutes));
    return DateTime.utc(dhaka.year, dhaka.month, dhaka.day);
  }

  // The group's own words stand at the end of the match.
  Place group(RegExpMatch m, int i) {
    final start = m.start + m[0]!.lastIndexOf(m[i]!);
    return flatText.place(start, start + m[i]!.length);
  }

  final digits = card[1]!.replaceAll(RegExp(r'\D'), '');
  use(PieceKind.account, group(card, 1));
  use(PieceKind.amount, group(total, 2));
  if (due != null) use(PieceKind.date, flatText.place(dueWords!.end + due.$2.start, dueWords.end + due.$2.end));
  return Bill(
    cardTail: digits.substring(max(0, digits.length - 4)),
    total: money(total),
    minimum: minimum == null ? null : money(minimum),
    billedOn: day(receivedAt),
    dueOn: due == null ? null : day(due.$1),
  );
}

/// A shop's own number for the order, which a corrected receipt repeats.
final _orderNumber = _anyCase(
  r'\b(?:order|receipt|invoice|trip|booking|bill)\s*(?:no\.?|number|id|#)\s*:?\s*#?([A-Z0-9][A-Z0-9-]{3,})\b',
);

/// The person checks every one, because a receipt can be wrong about how it was paid.
Understood _readCash(CashReceipt receipt, String flat, DateTime receivedAt, Use use) {
  use(PieceKind.amount, receipt.amount);
  use(PieceKind.kind, receipt.word, says: Kind.spend);
  final lines = Flat(receipt.lines).words;
  return Understood(
    Reading(
      kind: Kind.spend,
      direction: Direction.moneyOut,
      amount: Money(receipt.minor, receipt.currency),
      printedAt: _findDate(lines, receivedAt)?.$1,
      ref: _orderNumber.firstMatch(flat)?[1],
      isCash: true,
      doubts: ['The receipt says it was paid in cash.', if (!receipt.hasCurrency) 'No currency was stated.'],
    ),
  );
}

/// What may be saved of a message. A receipt keeps only its lines about money.
String partToKeep(String text, ReadResult result) => switch (result) {
  Understood(:final reading) when reading.isCash => cashReceipt(normalise(text.replaceFirst(_footer, '')))!.lines,
  _ => text,
};

/// Paying a card's bill names the card too, so the card's digits must be those of the account the message is about.
RegExpMatch? _cardWord(String flat, String? own) => own == null
    ? null
    : _creditCard.allMatches(flat).where((m) => m[1]!.endsWith(own) || own.endsWith(m[1]!)).firstOrNull;

/// Receipts and newsletters mention money too, so a saved email must show an account number or a balance, or say that it
/// was paid in cash.
bool isWorthSaving(String text, ReadResult result) => switch (result) {
  Ignored() => false,
  Bill() => true,
  Unclear() => _maskedAccount.hasMatch(text),
  Understood(:final reading) =>
    reading.isCash || reading.fromTail != null || reading.toTail != null || reading.balance != null,
};
