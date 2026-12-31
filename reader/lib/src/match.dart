/// Turns messages into entries: one entry per real event.
/// It merges only on strong evidence and asks a question otherwise.
library;

import 'dart:math';

import 'package:collection/collection.dart';

import 'types.dart';

const _duplicateWindow = Duration(minutes: 10);
const _lateCopyWindow = Duration(days: 1);
const _receiptWindow = Duration(days: 3);

/// A receipt with no order number and no printed time is taken as a correction only this soon after the first.
const _unsureReceiptWindow = Duration(hours: 2);
const _transferWorkingDays = 3;
const _paybackWindow = Duration(days: 7);
const _refundWindow = Duration(days: 60);

/// How long a bank may take to give back a card check or a charge that failed and was tried again.
const _reversalWindow = Duration(days: 14);

/// How far apart a ride receipt and the wallet payment to its driver can be.
const _driverWindow = Duration(hours: 2);
const _dhakaOffset = Duration(hours: 6);
const _home = 'BDT';

/// About how much taka one unit of each currency costs, from Bangladesh Bank and market rates of 23 to 27 December 2026.
/// Only a first guess: the person's own payments correct it.
const _usualRates = <String, double>{
  'USD': 125, 'EUR': 134, 'GBP': 160, 'CHF': 145, 'CAD': 87, 'AUD': 81.5, 'NZD': 67.4, //
  'INR': 1.35, 'NPR': 0.84, 'LKR': 0.374, 'PKR': 0.45, 'MVR': 8.1, 'SGD': 96, 'MYR': 30,
  'THB': 3.7, 'IDR': 0.0068, 'VND': 0.0048, 'CNY': 18.7, 'HKD': 15.9, 'JPY': 0.77, 'KRW': 0.094,
  'AED': 34, 'SAR': 33.3, 'QAR': 34.3, 'KWD': 405, 'OMR': 325, 'BHD': 331, 'TRY': 2.4,
};

/// A balance the bank printed in a message.
class Stated {
  const Stated(this.money, {required this.account, required this.at, required this.message, this.named = false});

  final Money money;

  /// The message wrote the currency. Only then is a card's amount left sure to be its taka or its dollar part.
  final bool named;
  final String account;
  final DateTime at;
  final String message;

  Map<String, Object?> toJson() => {
    ...money.toJson(),
    'account': account,
    'at': at.toIso8601String(),
    'message': message,
    if (named) 'named': true,
  };
}

class Entry {
  Entry({
    required this.id,
    required this.kind,
    required this.amount,
    required this.at,
    required this.messages,
    required this.stated,
    required this.clocks,
    required this.refs,
    required this.doubts,
    this.from,
    this.to,
    this.party,
    this.note,
  });

  final String id;
  Kind kind;

  /// An account id, or "ext:1234" for an account that is not yours.
  String? from;
  String? to;
  final Money amount;

  /// Real cost in home currency, when the balance shows it.
  int? taka;

  /// [taka] was worked out from a rate, because no balance has shown the real cost yet.
  bool isRough = false;
  final DateTime at;
  DateTime? arrivedAt;
  String? party;
  String? note;

  /// Ids of the messages this entry was made from.
  final List<String> messages;
  final List<Stated> stated;

  /// Clock times the bank printed, when it printed a time and not only a date.
  final List<DateTime> clocks;
  final List<String> refs;

  /// Reasons to check this entry. A second message that settles one removes it.
  List<String> doubts;

  /// Set when the balance suggests this charge was given back.
  bool maybeReversed = false;

  Map<String, Object?> toJson() => {
    'id': id,
    'kind': kind.code,
    'from': ?from,
    'to': ?to,
    'amount': amount.toJson(),
    'taka': ?taka,
    if (isRough) 'isRough': true,
    'at': at.toIso8601String(),
    'arrivedAt': ?arrivedAt?.toIso8601String(),
    'party': ?party,
    'note': ?note,
    'messages': messages,
    'stated': [for (final s in stated) s.toJson()],
    'doubts': doubts,
    if (maybeReversed) 'maybeReversed': true,
  };
}

/// Something only the person can settle. Each one becomes a card in the Inbox.
sealed class Question {
  const Question(this.type);

  /// The name the database uses.
  final String type;

  Map<String, Object?> toJson();
}

/// Two alerts that could be the same payment.
class PossibleDuplicate extends Question {
  const PossibleDuplicate(this.entries) : super('possible_duplicate');

  final List<String> entries;

  @override
  Map<String, Object?> toJson() => {'type': type, 'entries': entries};
}

/// Money that left one own account and reached another. The first entry is the money leaving.
class PossibleTransfer extends Question {
  const PossibleTransfer(this.entries) : super('possible_transfer');

  final List<String> entries;

  @override
  Map<String, Object?> toJson() => {'type': type, 'entries': entries};
}

/// Money that looks like someone's share of something the person paid for, or a shop's refund of it.
class PossiblePayback extends Question {
  const PossiblePayback({required this.entry, required this.purchases}) : super('possible_payback');

  final String entry;
  final List<String> purchases;

  @override
  Map<String, Object?> toJson() => {'type': type, 'entry': entry, 'purchases': purchases};
}

/// A purchase that several people seem to have paid parts of. The first part is the oldest.
class SharedPayment extends Question {
  const SharedPayment({required this.purchase, required this.parts}) : super('shared_payment');

  final String purchase;
  final List<String> parts;

  @override
  Map<String, Object?> toJson() => {'type': type, 'purchase': purchase, 'parts': parts};
}

/// A balance that went back up by exactly these charges.
class PossibleReversal extends Question {
  const PossibleReversal({required this.account, required this.minor, required this.entries})
    : super('possible_reversal');

  final String account;
  final int minor;
  final List<String> entries;

  @override
  Map<String, Object?> toJson() => {'type': type, 'account': account, 'minor': minor, 'entries': entries};
}

/// A balance that moved between two messages with nothing to explain it.
class MissingMoney extends Question {
  const MissingMoney({
    required this.account,
    required this.currency,
    required this.minor,
    required this.after,
    required this.before,
    this.hint,
    this.monthAgo,
    this.related = const [],
  }) : super('missing_money');

  final String account;
  final String currency;
  final int minor;
  final DateTime after;
  final DateTime before;
  final String? hint;

  /// When the same amount moved about a month before this.
  final DateTime? monthAgo;

  /// Entries on the person's other accounts with the same amount, the other way, around the same time.
  final List<String> related;

  @override
  Map<String, Object?> toJson() => {
    'type': type,
    'account': account,
    'currency': currency,
    'minor': minor,
    'after': after.millisecondsSinceEpoch,
    'before': before.millisecondsSinceEpoch,
    'hint': ?hint,
    'monthAgo': ?monthAgo?.millisecondsSinceEpoch,
    if (related.isNotEmpty) 'related': related,
  };
}

/// An entry the reader wasn't sure about.
class CheckReading extends Question {
  const CheckReading({required this.entries, required this.why, this.paidInBy}) : super('check_reading');

  final List<String> entries;
  final String why;

  /// The name on cash paid into an account. The person says whether it was their own cash.
  final String? paidInBy;

  @override
  Map<String, Object?> toJson() => {'type': type, 'entries': entries, 'why': why, 'paidInBy': ?paidInBy};
}

/// A message that made no entry. [unclear] marks money the reader could not understand, which a person should see.
class Skipped {
  const Skipped({required this.message, required this.why, required this.unclear});

  final String message;
  final String why;
  final bool unclear;

  Map<String, Object?> toJson() => {'message': message, 'why': why, 'unclear': unclear};
}

/// A gap in a balance that was worked out without asking, kept so it can be shown.
class Explained {
  const Explained({required this.account, required this.minor, required this.why});

  final String account;
  final int minor;
  final String why;

  Map<String, Object?> toJson() => {'account': account, 'minor': minor, 'why': why};
}

class MatchResult {
  final List<Entry> entries = [];
  final List<Question> questions = [];
  final List<Skipped> ignored = [];
  final List<Explained> explained = [];

  Map<String, Object?> toJson() => {
    'entries': [for (final e in entries) e.toJson()],
    'questions': [for (final q in questions) q.toJson()],
    'ignored': [for (final i in ignored) i.toJson()],
    'explained': [for (final e in explained) e.toJson()],
  };
}

/// The day's rates our server fetches from a public source (C34): taka for one unit of a currency, by currency and then
/// by day, as in `2026-12-30`.
typedef DayRates = Map<String, Map<String, double>>;

/// Rows of the `rates` table, each with a `day`, a `currency` and its `taka`.
DayRates dayRates(Iterable<Map<String, Object?>> rows) {
  final rates = <String, Map<String, double>>{};
  for (final r in rows) {
    final taka = num.parse('${r['taka']}').toDouble();
    rates.putIfAbsent(r['currency']! as String, () => {})['${r['day']}'.substring(0, 10)] = taka;
  }
  return rates;
}

MatchResult match(List<Message> messages, List<Account> accounts, {DayRates dayRates = const {}}) =>
    _Matcher(messages, accounts, {..._usualRates}, dayRates).run();

/// The work happens in five steps, in the order [run] calls them.
class _Matcher {
  _Matcher(List<Message> messages, this.accounts, this.rates, this.dayRates)
    : messages = messages.toList(),
      byId = {for (final m in messages) m.id: m} {
    // mergeSort keeps messages that arrived together in their original order.
    mergeSort(this.messages, compare: (a, b) => _when(a).compareTo(_when(b)));
  }

  final List<Message> messages;
  final Map<String, Message> byId;
  final List<Account> accounts;

  /// Taka for one unit of each currency, corrected as real costs are seen.
  final Map<String, double> rates;

  final DayRates dayRates;

  /// Every rate that a balance proved, by currency and in the order it was found.
  final seenRates = <String, List<(DateTime, double)>>{};
  final result = MatchResult();

  List<Entry> get entries => result.entries;
  List<Question> get questions => result.questions;

  MatchResult run() {
    for (final message in messages) {
      switch (message.result) {
        case Understood(:final reading):
          _add(message, reading);
        case Ignored(:final why):
          result.ignored.add(Skipped(message: message.id, why: why, unclear: false));
        case Unclear(:final why):
          result.ignored.add(Skipped(message: message.id, why: why, unclear: true));
        case Bill():
          break; // A bill is no payment. The ledger keeps it apart.
      }
    }
    _joinPaidToDriver();
    for (final e in entries) {
      if (e.doubts.isNotEmpty) questions.add(CheckReading(entries: [e.id], why: e.doubts.join(' ')));
    }
    _pairTransfers();
    _checkBalances();
    _costForeign();
    _findPaybacks();
    _findShared();
    _findRefunds();
    // Money the person moved to themselves is known by its two accounts, not by their own name in the remarks.
    for (final e in entries) {
      if (e.kind != Kind.transfer) continue;
      // Cash paid in under a name may be someone else's money. It stays a move until the person says so.
      if (e.party case final name? when e.from == _cash && e.messages.any(_paidInCash)) {
        questions.add(CheckReading(entries: [e.id], why: 'Who paid in this cash?', paidInBy: name));
      }
      e.party = null;
    }
    return result;
  }

  Account? _account(String? id) => accounts.firstWhereOrNull((a) => a.id == id);
  bool _paidInCash(String message) => switch (byId[message]?.result) {
    Understood(:final reading) => reading.fromCash,
    _ => false,
  };

  String? get _cash => accounts.firstWhereOrNull((a) => a.type == 'cash')?.id;
  bool _isMine(String? id) => _account(id) != null;

  /// The account a message is about, or the one on the other side of it.
  String? _byTail(String? tail, {required bool own}) {
    if (tail == null) return null;
    // Three digits are enough for the account a message is about, but not to claim the other side is yours too.
    if (own || tail.length > 3) {
      final hit = accounts.firstWhereOrNull((a) => a.tails.any((t) => t.endsWith(tail) || tail.endsWith(t)));
      if (hit != null) return hit.id;
    }
    return 'ext:$tail';
  }

  String? _byName(String? name) {
    if (name == null) return null;
    final lower = name.toLowerCase();
    return accounts.firstWhereOrNull((a) => a.aliases.any((x) => lower.contains(x.toLowerCase())))?.id;
  }

  String? _bySender(String sender) => accounts.firstWhereOrNull((a) => a.isSentBy(sender))?.id;

  // Step 1: make an entry from each message, or join it to the entry that is already there.

  void _add(Message message, Reading reading) {
    final at = _when(message);
    final isOut = reading.direction == Direction.moneyOut;
    var from = _byTail(reading.fromTail, own: isOut);
    var to = _byTail(reading.toTail, own: !isOut);
    // Someone else's account can end in the same digits as yours.
    if (from != null && from == to) {
      if (isOut) {
        to = 'ext:${reading.toTail}';
      } else {
        from = 'ext:${reading.fromTail}';
      }
    }
    if (reading.isCash) {
      from = _cash;
    } else if (isOut) {
      from ??= _bySender(message.sender);
    } else {
      to ??= _bySender(message.sender);
      from ??= _byName(reading.party);
    }

    if (reading.kind == Kind.cashWithdrawal) to ??= _cash;
    if (reading.fromCash) from = _cash ?? from;

    final own = isOut ? from : to;
    final balance = reading.balance;
    final entry = Entry(
      id: message.id,
      kind: reading.kind,
      from: from,
      to: to,
      amount: reading.amount,
      at: at,
      party: reading.party,
      note: reading.note,
      messages: [message.id],
      stated: [
        if (balance != null && own != null && _isMine(own))
          Stated(balance, account: own, at: at, message: message.id, named: reading.balanceNamed),
      ],
      clocks: [?_printedClock(reading.printedAt)],
      refs: [?reading.ref],
      doubts: reading.doubts,
    );

    final corrected = reading.isCash ? _correctedReceipt(entry) : null;
    if (corrected == entry) return;
    final (:twin, :unsure) = corrected == null ? _findTwin(entry, message) : (twin: null, unsure: corrected);
    if (twin != null) {
      _join(twin, entry);
    } else {
      entries.add(entry);
      if (unsure != null && corrected != null) {
        // The newer receipt comes first, so "Just one" keeps its amount. The older one is asked about here instead.
        unsure.doubts = [];
        questions.add(PossibleDuplicate([entry.id, unsure.id]));
      } else if (unsure != null) {
        questions.add(PossibleDuplicate([unsure.id, entry.id]));
      }
    }
  }

  /// A shop can send the receipt again with another amount, such as after a tip. With the same order number, or the
  /// same printed time and no other order number, the newer one corrects the older: one entry, with the newer amount
  /// and the older entry's id, so what the person changed stays. Then [next] is given back.
  ///
  /// With nothing to tell them apart, the older receipt is given back, and the person is asked.
  Entry? _correctedReceipt(Entry next) {
    final party = next.party?.toLowerCase();
    if (party == null) return null;
    for (final old in entries.reversed) {
      if (next.at.difference(old.at) > _receiptWindow) break;
      if (old.from != next.from || old.party?.toLowerCase() != party) continue;
      final bothRefs = old.refs.isNotEmpty && next.refs.isNotEmpty;
      final sameRef = bothRefs && old.refs.any(next.refs.contains);
      final sameClock = old.clocks.isNotEmpty && old.clocks.any(next.clocks.contains);
      final nothingToTell =
          old.refs.isEmpty &&
          next.refs.isEmpty &&
          old.clocks.isEmpty &&
          next.clocks.isEmpty &&
          old.amount != next.amount;
      if (nothingToTell && next.at.difference(old.at) <= _unsureReceiptWindow) return old;
      if (!sameRef && !(sameClock && !bothRefs)) continue;
      entries[entries.indexOf(old)] = Entry(
        id: old.id,
        kind: next.kind,
        from: next.from,
        to: next.to,
        amount: next.amount,
        at: old.at,
        party: old.party,
        note: next.note ?? old.note,
        messages: [...old.messages, ...next.messages],
        stated: [...old.stated, ...next.stated],
        clocks: [...old.clocks, ...next.clocks],
        refs: {...old.refs, ...next.refs}.toList(),
        doubts: next.doubts,
      );
      return next;
    }
    return null;
  }

  /// Looks for an entry about the same payment. [unsure] is one that might be, with nothing to prove it.
  ({Entry? twin, Entry? unsure}) _findTwin(Entry next, Message message) {
    Entry? twin;
    Entry? unsure;
    final balance = next.stated.firstOrNull;
    final clock = next.clocks.firstOrNull;

    for (final e in entries.reversed) {
      final gap = next.at.difference(e.at);
      if (gap > _lateCopyWindow) break;
      if (e.amount != next.amount) continue;
      if (e.from != null && next.from != null && e.from != next.from) continue;
      if (e.to != null && next.to != null && e.to != next.to) continue;
      final sharesAnAccount = (next.from != null && e.from == next.from) || (next.to != null && e.to == next.to);
      if (!sharesAnAccount) continue;

      final theirs = [
        if (balance != null)
          for (final s in e.stated)
            if (s.account == balance.account && s.money.currency == balance.money.currency) s.money.minor,
      ];
      final sameBalance = theirs.any((minor) => minor == balance!.money.minor);
      // A zero balance beside a real one is a blank field, not a reading.
      final otherBalance = theirs.any((m) => m != balance!.money.minor && m > 0 && balance.money.minor > 0);
      // A charge that was given back and made again lands on the same balance at a different time.
      final otherTime =
          clock != null &&
          e.clocks.isNotEmpty &&
          e.clocks.every((c) => c.difference(clock).abs() > const Duration(minutes: 2));
      if (sameBalance && otherTime) continue;
      if (sameBalance || next.refs.any(e.refs.contains)) return (twin: e, unsure: unsure);
      if (otherBalance || gap > _duplicateWindow) continue;

      final sameSender = e.messages.any((id) {
        final other = byId[id]!;
        return other.sender == message.sender && other.channel == message.channel;
      });
      if (sameSender) {
        unsure ??= e;
      } else {
        twin ??= e;
      }
    }
    return (twin: twin, unsure: unsure);
  }

  bool _isCashReceipt(Entry e) => e.messages.any((id) => _readingOf(id)?.isCash ?? false);
  Reading? _readingOf(String message) => switch (byId[message]?.result) {
    Understood(:final reading) => reading,
    _ => null,
  };

  /// A ride app writes "Cash" for whatever the person handed the driver, and that is often a wallet's Send Money. The
  /// one payment of the same amount, from a wallet or bank account and close in time, is that payment: one entry, from
  /// that account, so the ride isn't counted twice or put on Cash. A card would have been named on the receipt.
  void _joinPaidToDriver() {
    for (final receipt in entries.where(_isCashReceipt).toList()) {
      final fits = entries.where((e) {
        final account = _account(e.from);
        return account != null &&
            account.type != 'card' &&
            account.type != 'cash' &&
            !_isMine(e.to) &&
            (e.kind == Kind.spend || e.kind == Kind.transferOut) &&
            e.amount == receipt.amount &&
            !_isCashReceipt(e) &&
            e.at.difference(receipt.at).abs() <= _driverWindow;
      }).toList();
      if (fits.length != 1) continue;
      final paid = fits.single;
      final shop = receipt.party;
      receipt
        ..from = null
        ..doubts = [];
      _join(paid, receipt);
      paid
        ..kind = Kind.spend
        ..party = shop ?? paid.party;
      entries.remove(receipt);
    }
  }

  void _join(Entry twin, Entry copy) {
    twin.messages.addAll(copy.messages);
    twin.stated.addAll(copy.stated);
    twin.refs.addAll(copy.refs);
    twin.clocks.addAll(copy.clocks);
    twin.doubts = twin.doubts.where(copy.doubts.contains).toList();
    twin.from ??= copy.from;
    twin.to ??= copy.to;
    twin.party ??= copy.party;
    twin.note ??= copy.note;
    if ((twin.kind == Kind.transferOut || twin.kind == Kind.spend) && _isMine(twin.to)) twin.kind = Kind.transfer;
  }

  // Step 2: join the two halves of a move between your own accounts.

  void _pairTransfers() {
    const leaving = {Kind.transferOut, Kind.transfer, Kind.cardPayment};
    const arriving = {Kind.transferIn, Kind.moneyIn, Kind.cardPayment};

    for (final out in entries.toList()) {
      if (!_isMine(out.from) || !leaving.contains(out.kind) || out.arrivedAt != null) continue;
      if (out.to != null && !_isMine(out.to)) continue;
      final fits = entries.where((e) {
        return e != out &&
            e.from == null &&
            _isMine(e.to) &&
            e.to != out.from &&
            arriving.contains(e.kind) &&
            e.amount == out.amount &&
            (out.to == null || out.to == e.to) &&
            !e.at.isBefore(out.at.subtract(_duplicateWindow)) &&
            _workingDaysBetween(out.at, e.at) <= _transferWorkingDays;
      }).toList();
      if (fits.isEmpty) continue;

      if (out.to != null) {
        final arrival = fits.first;
        out.arrivedAt = arrival.at;
        out.messages.addAll(arrival.messages);
        out.stated.addAll(arrival.stated);
        out.kind = Kind.transfer;
        entries.remove(arrival);
      } else {
        questions.add(PossibleTransfer([out.id, for (final f in fits) f.id]));
      }
    }
    for (final e in entries) {
      if (_isMine(e.from) && _isMine(e.to) && e.kind != Kind.cashWithdrawal) e.kind = Kind.transfer;
    }
  }

  // Step 3: compare every balance a bank printed with the one the entries add up to.

  void _checkBalances() {
    final pools = <(String, String)>{
      for (final e in entries)
        for (final s in e.stated) (s.account, s.money.currency),
    };
    for (final (account, currency) in pools) {
      _BalanceCheck(this, account, currency).run();
    }
  }

  // Step 4: give foreign payments a cost in taka when no balance showed one, as on a card with a limit in dollars.

  void sawRate(String currency, DateTime at, double rate) {
    rates[currency] = rate;
    seenRates.putIfAbsent(currency, () => []).add((at, rate));
  }

  void _costForeign() {
    final byTime = [...entries]..sort((a, b) => a.at.compareTo(b.at));
    bool isOpen(Entry e) => e.amount.currency != _home && (_isMine(e.from) || _isMine(e.to)) && e.taka == null;

    // Paying a foreign bill shows the real rate of what it pays for. The oldest purchases are paid first.
    final unpaid = {
      for (final e in byTime)
        if (isOpen(e) && e.kind == Kind.spend) e: e.amount.minor,
    };
    for (final bill in byTime) {
      if (!_isMine(bill.to) || bill.taka == null || bill.isRough || bill.amount.currency == _home) continue;
      if (bill.kind != Kind.cardPayment && bill.kind != Kind.transfer) continue;
      var left = bill.amount.minor;
      final rate = bill.taka! / bill.amount.minor;
      for (final e in [...unpaid.keys]) {
        if (left == 0 || !e.at.isBefore(bill.at)) break;
        if (e.from != bill.to || e.amount.currency != bill.amount.currency) continue;
        final paid = min(left, unpaid[e]!);
        left -= paid;
        unpaid[e] = unpaid[e]! - paid;
        if (unpaid[e] == 0) {
          e.taka = (e.amount.minor * rate).round();
          unpaid.remove(e);
        }
      }
    }

    for (final e in byTime.where(isOpen)) {
      if (rateAt(e.amount.currency, e.at) case final rate?) {
        e
          ..taka = (e.amount.minor * rate).round()
          ..isRough = true;
      } else {
        // Without any rate nobody knows what it cost, so the person says.
        result.ignored.add(
          Skipped(message: e.id, why: 'No taka cost for ${e.amount.currency} is known', unclear: true),
        );
      }
    }
  }

  /// The first that exists: the person's own proven rate within 30 days, the day's rate, the person's own older rate
  /// (Claude's suggestion, waiting for Mahin), the usual one.
  double? rateAt(String currency, DateTime at) {
    final seen = seenRates[currency] ?? const [];
    return _ownRate(seen.where((r) => r.$1.difference(at).abs() <= const Duration(days: 30)), at) ??
        _dayRate(currency, at) ??
        _ownRate(seen, at) ??
        rates[currency];
  }

  /// The newest proven rate up to then, or else the first one after it.
  double? _ownRate(Iterable<(DateTime, double)> seen, DateTime at) {
    if (seen.isEmpty) return null;
    final before = seen.where((r) => !r.$1.isAfter(at));
    final best = before.isEmpty
        ? seen.reduce((a, b) => b.$1.isBefore(a.$1) ? b : a)
        : before.reduce((a, b) => b.$1.isBefore(a.$1) ? a : b);
    return best.$2;
  }

  /// The rate of the newest day up to the day in Dhaka, at most a week before. A later day only when no earlier one is
  /// kept, so an estimate doesn't change when the next day's rate arrives.
  double? _dayRate(String currency, DateTime at) {
    final days = dayRates[currency];
    if (days == null) return null;
    final day = at.add(_dhakaOffset);
    String text(int shift) => day.add(Duration(days: shift)).toIso8601String().substring(0, 10);
    for (var back = 0; back <= 7; back++) {
      if (days[text(-back)] case final rate?) return rate;
    }
    if (days.keys.any((d) => d.compareTo(text(0)) < 0)) return null;
    for (var ahead = 1; ahead <= 7; ahead++) {
      if (days[text(ahead)] case final rate?) return rate;
    }
    return null;
  }

  // Step 5: money from someone else that looks like their share of something you paid for. Always asked, never assumed.

  void _findPaybacks() {
    final uses = <String, int>{};
    for (final e in entries) {
      if (e.note == null) continue;
      for (final word in _words(e)) {
        uses[word] = (uses[word] ?? 0) + 1;
      }
    }
    // A word on many remarks is the bank's own wording, not a reason someone typed.
    List<String> telling(Entry e) => _words(e).where((w) => (uses[w] ?? 0) < 4).toList();

    for (final e in entries) {
      if (!_isMine(e.to) || _isMine(e.from) || !{Kind.transferIn, Kind.moneyIn}.contains(e.kind)) continue;
      final before = entries.where((p) {
        return (p.kind == Kind.spend || p.kind == Kind.transferOut) &&
            _isMine(p.from) &&
            !p.maybeReversed &&
            p.amount.currency == e.amount.currency &&
            p.at.isBefore(e.at) &&
            e.at.difference(p.at) <= _paybackWindow;
      }).toList();
      final reason = telling(e);
      final mentioned = before.where((p) => telling(p).any((a) => reason.any((b) => _alike(a, b)))).toList();
      final sameAmount = before.where((p) {
        return p.amount.minor == e.amount.minor && e.at.difference(p.at) <= const Duration(days: 2);
      }).toList();
      final fits = mentioned.isNotEmpty ? mentioned : sameAmount;
      if (_total(fits) >= e.amount.minor) {
        questions.add(PossiblePayback(entry: e.id, purchases: [for (final p in fits) p.id]));
      }
    }
  }

  /// Several people who each send a part of one purchase: equal shares of it, or parts that add up to exactly all of it.
  /// One sum alone matches too easily by chance, so it takes two.
  void _findShared() {
    final asked = {
      for (final q in questions)
        if (q is PossiblePayback) q.entry: q.purchases,
    };
    final used = <String>{};
    final purchases = entries.where((p) {
      return (p.kind == Kind.spend || p.kind == Kind.transferOut) && _isMine(p.from) && !p.maybeReversed;
    }).toList()..sort((a, b) => b.at.compareTo(a.at));
    for (final p in purchases) {
      final sent = entries.where((e) {
        return _isMine(e.to) &&
            !_isMine(e.from) &&
            {Kind.transferIn, Kind.moneyIn}.contains(e.kind) &&
            !used.contains(e.id) &&
            (asked[e.id]?.contains(p.id) ?? true) &&
            e.amount.currency == p.amount.currency &&
            e.amount.minor < p.amount.minor &&
            e.at.isAfter(p.at) &&
            e.at.difference(p.at) <= _paybackWindow;
      }).toList()..sort((a, b) => a.at.compareTo(b.at));
      if (sent.length < 2) continue;
      final parts = _addUpTo(sent.take(8).toList(), p.amount.minor) ?? _equalShares(sent, p.amount.minor);
      if (parts == null) continue;
      final ids = [for (final e in parts) e.id];
      used.addAll(ids);
      questions
        ..removeWhere((q) => q is PossiblePayback && ids.contains(q.entry))
        ..add(SharedPayment(purchase: p.id, parts: ids));
    }
  }

  /// The largest group of people who each sent the same share of [whole], such as three of the four who ate.
  static List<Entry>? _equalShares(List<Entry> sent, int whole) {
    final groups = groupBy(sent, (e) => e.amount.minor).entries.where((group) {
      final people = whole ~/ group.key;
      return whole % group.key == 0 && people <= 10 && group.value.length >= 2 && group.value.length <= people;
    });
    return groups.isEmpty ? null : maxBy(groups, (group) => group.key * group.value.length)!.value;
  }

  /// A refund belongs to a purchase on the same account that cost at least as much. The shop's name says which one, and
  /// where that doesn't help, the exact amount does.
  void _findRefunds() {
    for (final e in entries) {
      // A refund inside a shop's own app names no account. It can belong only to a purchase from that shop.
      final inShop = e.to == null && e.from == null && e.stated.isEmpty;
      if (e.kind != Kind.refund || !(_isMine(e.to) || inShop)) continue;
      final before = entries.where((p) {
        return p.kind == Kind.spend &&
            (inShop ? _isMine(p.from) : p.from == e.to) &&
            !p.maybeReversed &&
            p.amount.currency == e.amount.currency &&
            p.amount.minor >= e.amount.minor &&
            p.at.isBefore(e.at) &&
            e.at.difference(p.at) <= _refundWindow;
      }).toList();
      final shop = _words(e);
      final sameShop = before.where((p) => _words(p).any((a) => shop.any((b) => _alike(a, b)))).toList();
      final sameAmount = before.where((p) => p.amount == e.amount).toList();
      final both = sameShop.where(sameAmount.contains).toList();
      final fits = (inShop ? [both, sameShop] : [both, sameShop, sameAmount]).firstWhereOrNull((s) => s.isNotEmpty);
      // The money stays with the shop, so it is shown on the purchase's account until the person answers.
      if (inShop && fits != null) e.to = fits.last.from;
      if (fits != null) questions.add(PossiblePayback(entry: e.id, purchases: [for (final p in fits) p.id]));
    }
  }
}

/// One entry seen from one account: money in is +1, money out is -1.
class _Leg {
  _Leg(this.entry, this.sign, this.at, this.stated, {required this.statedElsewhere});

  final Entry entry;
  final int sign;
  final DateTime at;

  /// The balance printed for this account and currency, if any.
  final int? stated;

  /// The bank printed a balance in another currency, so this one did not move.
  final bool statedElsewhere;
}

class _Gap {
  _Gap(this.minor, this.after, this.before);

  final int minor;
  final DateTime after;
  final DateTime before;
  bool open = false;
}

/// Walks through one account in one currency and explains, or asks about, each gap.
class _BalanceCheck {
  _BalanceCheck(this.matcher, this.account, this.currency);

  final _Matcher matcher;
  final String account;
  final String currency;
  final gaps = <_Gap>[];
  late final List<_Leg> legs = _findLegs();

  Map<String, double> get rates => matcher.rates;

  List<_Leg> _findLegs() {
    final found = <_Leg>[];
    for (final e in matcher.entries) {
      if (e.from != account && e.to != account) continue;
      final arriving = e.to == account;
      final here = e.stated.where((s) => s.account == account);
      found.add(
        _Leg(
          e,
          arriving ? 1 : -1,
          arriving ? e.arrivedAt ?? e.at : e.at,
          here.firstWhereOrNull((s) => s.money.currency == currency && s.money.minor > 0)?.money.minor,
          statedElsewhere: here.any((s) => s.money.currency != currency),
        ),
      );
    }
    mergeSort(found, compare: (a, b) => a.at.compareTo(b.at));
    // One message that came late puts a balance in the wrong place. The time it printed can show the right one.
    final byClock = [...found];
    DateTime printed(_Leg leg) => leg.sign < 0 ? leg.entry.clocks.firstOrNull ?? leg.at : leg.at;
    mergeSort(byClock, compare: (a, b) => printed(a).compareTo(printed(b)));
    return _gapsIn(byClock) < _gapsIn(found) ? byClock : found;
  }

  int _gapsIn(List<_Leg> legs) {
    var count = 0;
    int? expected;
    for (final leg in legs) {
      if (expected != null && leg.entry.amount.currency == currency) expected += leg.sign * leg.entry.amount.minor;
      if (leg.stated == null) continue;
      if (expected != null && expected != leg.stated) count++;
      expected = leg.stated;
    }
    return count;
  }

  void run() {
    int? expected;
    late DateTime checkedAt;
    for (final (index, leg) in legs.indexed) {
      final amount = leg.entry.amount;
      final foreign = amount.currency != currency;
      if (!foreign && expected != null) expected += leg.sign * amount.minor;
      final stated = leg.stated;
      if (stated == null) continue;
      if (expected != null) {
        var gap = stated - expected;
        if (foreign && !leg.statedElsewhere) gap = _takeCost(leg, gap);
        if (gap != 0) gaps.add(_explain(gap, index, checkedAt, leg.at));
      }
      expected = stated;
      checkedAt = leg.at;
    }
    _askAboutOpenGaps();
  }

  /// A foreign purchase costs what left the taka balance, if that is close to the usual rate. Gives back what is left to
  /// explain.
  int _takeCost(_Leg leg, int gap) {
    final e = leg.entry;
    final foreign = e.amount.currency;
    if (currency != _home || gap.sign != leg.sign) return gap;
    final usual = rates[foreign];
    final rate = gap.abs() / e.amount.minor;
    // The first time, the usual rate may be a little old.
    final apart = foreign == 'USD' || matcher.seenRates.containsKey(foreign) ? 0.05 : 0.1;
    if (usual == null) {
      // Nothing to compare with, so another payment could hide in it.
      e.taka = gap.abs();
      matcher.questions.add(CheckReading(entries: [e.id], why: 'The first payment in $foreign'));
      return 0;
    }
    if ((rate / usual - 1).abs() < apart) {
      e.taka = gap.abs();
      matcher.sawRate(foreign, leg.at, rate);
      return 0;
    }
    final about = (e.amount.minor * usual).round();
    if (gap.abs() < about) return gap;
    // Something else left the balance as well. Only that part is asked about.
    e
      ..taka = about
      ..isRough = true;
    return gap - leg.sign * about;
  }

  _Gap _explain(int minor, int index, DateTime after, DateTime before) {
    final gap = _Gap(minor, after, before);
    void explained(String why) =>
        matcher.result.explained.add(Explained(account: account, minor: minor.abs(), why: why));

    final held = gaps.firstWhereOrNull((g) {
      return g.open && g.minor == -minor && before.difference(g.before) < const Duration(days: 14);
    });
    if (held != null) {
      held.open = false;
      explained('held and then released');
      return gap;
    }

    final earlier = legs.sublist(0, index);
    // Card networks settle a few days later at a slightly different rate.
    final settled = earlier.reversed.firstWhereOrNull((l) {
      final taka = l.entry.taka ?? 0;
      return l.sign < 0 &&
          taka != 0 &&
          l.entry.amount.currency != currency &&
          before.difference(l.at) < const Duration(days: 5) &&
          minor.abs() < taka * 0.01;
    });
    if (settled != null) {
      settled.entry.taka = settled.entry.taka! - minor;
      explained('final exchange rate on a foreign purchase');
      return gap;
    }

    if (minor > 0) {
      final recent = [
        for (final l in earlier.skip(max(0, index - 5)))
          if (l.sign < 0 && !l.entry.maybeReversed && before.difference(l.at) < const Duration(days: 2)) l.entry,
      ];
      final givenBack = _addUpTo(recent, minor) ?? _lateReversal(earlier, Money(minor, currency), before);
      if (givenBack != null) {
        for (final e in givenBack) {
          e.maybeReversed = true;
        }
        matcher.questions.add(
          PossibleReversal(account: account, minor: minor, entries: [for (final e in givenBack) e.id]),
        );
        return gap;
      }
    } else {
      final bill = matcher.entries.firstWhereOrNull((e) {
        final rate = rates[e.amount.currency];
        return e.to == account &&
            e.amount.currency != currency &&
            e.at.isAfter(after) &&
            !e.at.isAfter(before) &&
            rate != null &&
            (-minor / e.amount.minor / rate - 1).abs() < 0.05;
      });
      if (bill != null) {
        bill.taka = -minor;
        matcher.sawRate(bill.amount.currency, bill.at, -minor / bill.amount.minor);
        // Money from outside makes what is left rise. It falls only when the card's taka part paid its dollar part, so
        // that is a move inside the card, never a payment from nowhere (CC20).
        final asked = matcher.questions.any((q) => q is PossibleTransfer && q.entries.contains(bill.id));
        if (bill.from == null && !asked && matcher._account(account)?.type == 'card') {
          bill
            ..from = account
            ..kind = Kind.transfer;
        }
        explained('paid the ${bill.amount.currency} bill');
        return gap;
      }
    }
    gap.open = true;
    return gap;
  }

  void _askAboutOpenGaps() {
    for (final g in gaps.where((g) => g.open)) {
      final monthly = gaps.where((o) {
        final apart = o.before.difference(g.before).abs();
        return o.minor == g.minor && apart > const Duration(days: 20) && apart < const Duration(days: 40);
      });
      matcher.questions.add(
        MissingMoney(
          account: account,
          currency: currency,
          minor: g.minor,
          after: g.after,
          before: g.before,
          hint: monthly.isNotEmpty ? 'the same amount moved about a month apart' : _roundDollarHint(g.minor),
          monthAgo: monthly.where((o) => o.before.isBefore(g.before)).lastOrNull?.before,
          related: _sameElsewhere(g),
        ),
      );
    }
  }

  /// Such as the ৳4,000 that left a bank just before a card had ৳4,000 more.
  List<String> _sameElsewhere(_Gap gap) => [
    for (final e in matcher.entries)
      if (e.from != account && e.to != account && e.amount == Money(gap.minor.abs(), currency))
        if (gap.minor > 0
            ? matcher._isMine(e.from) && !matcher._isMine(e.to) && e.kind != Kind.cashWithdrawal
            : matcher._isMine(e.to) && !matcher._isMine(e.from) && e.kind != Kind.refund)
          if (e.at.isAfter(gap.after.subtract(const Duration(days: 3))) &&
              e.at.isBefore(gap.before.add(const Duration(days: 1))))
            e.id,
  ];

  String? _roundDollarHint(int minor) {
    if (matcher._account(account)?.type != 'card') return null;
    final cents = minor.abs() / rates['USD']!;
    final dollars = (cents / 100).round();
    if (cents < 100 || (cents - dollars * 100).abs() >= 0.5) return null;
    return 'exactly USD $dollars at your usual rate';
  }
}

/// When the payment happened. A message's own date wins over its arrival, as for old SMS sent on together. Within a day
/// the arrival is kept: it has the real clock, and a printed time may be in another time zone or only a date.
DateTime _when(Message message) {
  final printed = switch (message.result) {
    Understood(:final reading) => reading.printedAt,
    _ => null,
  };
  if (printed == null || message.receivedAt.difference(printed) <= const Duration(days: 1)) return message.receivedAt;
  return printed;
}

DateTime? _printedClock(DateTime? printed) {
  // A bare date is read as midnight in Dhaka, which says nothing about the time.
  if (printed == null) return null;
  final local = printed.add(_dhakaOffset);
  return local.hour == 0 && local.minute == 0 && local.second == 0 ? null : printed;
}

/// Friday and Saturday are the weekend in Bangladesh.
int _workingDaysBetween(DateTime from, DateTime to) {
  const day = Duration(days: 1);
  var days = 0;
  for (var t = from.add(day); !t.isAfter(to); t = t.add(day)) {
    final weekday = t.add(_dhakaOffset).weekday;
    if (weekday != DateTime.friday && weekday != DateTime.saturday) days++;
  }
  return days;
}

const _commonWords = {
  'app', 'trans', 'transfer', 'payment', 'inward', 'bank', 'ltd', //
  'from', 'account', 'the', 'shop', 'dhaka', 'bangladesh',
};
final _word = RegExp(r'\p{L}{3,}', unicode: true);

Set<String> _words(Entry e) {
  final text = '${e.party ?? ''} ${e.note ?? ''}'.toLowerCase();
  return {for (final m in _word.allMatches(text)) m[0]!}.difference(_commonWords);
}

bool _alike(String a, String b) => a == b || (min(a.length, b.length) >= 4 && (a.startsWith(b) || b.startsWith(a)));

/// A bank can give back a card check, or a charge that failed and was tried again, days later and with no message.
/// Only one earlier charge of exactly that amount fits, or the first of a charge made twice at one shop within an hour,
/// which is the retry. Null when more than one could be it.
List<Entry>? _lateReversal(List<_Leg> earlier, Money back, DateTime before) {
  final same = [
    for (final l in earlier)
      if (l.sign < 0 && !l.entry.maybeReversed && l.entry.amount == back && before.difference(l.at) < _reversalWindow)
        l.entry,
  ];
  if (same.length == 1) return same;
  final retried = [
    for (final (i, e) in same.indexed)
      if (same
          .skip(i + 1)
          .any((later) => later.party == e.party && later.at.difference(e.at) <= const Duration(hours: 1)))
        e,
  ];
  return retried.length == 1 ? retried : null;
}

int _total(List<Entry> entries) => entries.fold(0, (sum, e) => sum + e.amount.minor);

/// The latest few charges that add up exactly to the amount given back, or null.
List<Entry>? _addUpTo(List<Entry> entries, int target) {
  final latestFirst = entries.reversed.toList();
  // Each bit of the mask says whether one charge is in the group.
  for (var mask = 1; mask < 1 << latestFirst.length; mask++) {
    final pick = [
      for (final (i, e) in latestFirst.indexed)
        if (mask & (1 << i) != 0) e,
    ];
    if (_total(pick) == target) return pick.reversed.toList();
  }
  return null;
}
