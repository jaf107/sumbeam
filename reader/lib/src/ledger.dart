/// Turns everything read from a person's messages into the rows to save: entries, balances and Inbox questions.
/// The device and the server both use it, and only they read and write the rows.
library;

import 'account_names.dart';
import 'limit_kind.dart';
import 'match.dart';
import 'types.dart';

/// An account as it is saved: what the matcher needs, and whether it was merged into another or removed.
class AccountRow {
  const AccountRow(this.account, {this.mergedInto, this.goneAt, this.closedAt, this.limitKind});

  factory AccountRow.fromJson(Map<String, Object?> json) => AccountRow(
    Account.fromJson(json),
    mergedInto: json['merged_into'] as String?,
    goneAt: _time(json['gone_at']),
    closedAt: _time(json['closed_at']),
    limitKind: json['limit_kind'] as String?,
  );

  final Account account;
  final String? mergedInto;

  /// When the person removed it. Nothing new appears on it after that.
  final DateTime? goneAt;

  /// When the person closed this card. Everything on it keeps counting (CC23).
  final DateTime? closedAt;

  /// How the person says this card's limit works: "one" or "parts". Null until they say (CC19).
  final String? limitKind;

  static DateTime? _time(Object? at) => at == null ? null : DateTime.parse(at as String).toUtc();
}

/// Follows merged accounts to the one that is still in the list.
String Function(String id) finalAccount(Iterable<({String id, String? mergedInto})> accounts) {
  final next = {for (final a in accounts) a.id: a.mergedInto};
  return (id) {
    final seen = <String>{};
    while (next[id] != null && seen.add(id)) {
      id = next[id]!;
    }
    return id;
  };
}

/// An account that was merged into another one is gone from the list, and its messages are about that other one.
List<AccountRow> joinMerged(List<AccountRow> rows) {
  final finalId = finalAccount([for (final r in rows) (id: r.account.id, mergedInto: r.mergedInto)]);
  return [
    for (final row in rows.where((r) => r.mergedInto == null))
      () {
        final parts = [row, ...rows.where((r) => r.mergedInto != null && finalId(r.account.id) == row.account.id)];
        List<String> all(List<String> Function(Account a) field) =>
            {for (final p in parts) ...field(p.account)}.toList();
        final a = row.account;
        return AccountRow(
          Account(
            id: a.id,
            name: a.name,
            type: a.type,
            tails: all((p) => p.tails),
            senders: all((p) => p.senders),
            aliases: all((p) => p.aliases),
          ),
          goneAt: row.goneAt,
          closedAt: row.closedAt,
          limitKind: row.limitKind,
        );
      }(),
  ];
}

/// What one rebuild saves. [questions] still include those about entries the person deleted; leave those out.
class Ledger {
  Ledger._(this.entries, this.balances, this.questions, this.bills);

  /// Ready to save, with the messages of each and the last digits each message shows.
  final List<Map<String, Object?>> entries;

  /// What the banks said is left. Never for a card, because a card's message states its limit.
  final List<Map<String, Object?>> balances;

  /// Each has a `key`, a `type` and a `detail`. Those about entries also list them in `about`.
  final List<Map<String, Object?>> questions;

  /// Card bills read from the bank's email, one for each card and day. The person's own bill always wins over these.
  final List<Map<String, Object?>> bills;

  Map<String, Object?> toJson() => {'entries': entries, 'balances': balances, 'questions': questions, 'bills': bills};
}

/// Matches all of a person's messages again. [answeredAccounts] are the keys of new-account questions that were
/// answered, and [answeredParts] the entries already asked about as part of a shared payment. [rates] are the day's rates.
Ledger ledger(
  List<Message> messages,
  List<AccountRow> accountRows, {
  BankNames banks = const {},
  Set<String> answeredAccounts = const {},
  Set<String> answeredParts = const {},
  Map<String, String> shops = const {},
  DayRates rates = const {},
}) {
  final rows = joinMerged(accountRows);
  final accounts = [for (final r in rows) r.account];
  final named = [for (final m in messages) _withShop(m, banks)];
  final result = match(named, accounts, dayRates: rates);
  _joinPlaces(result.entries, shops);

  final known = {for (final a in accounts) a.id};
  bool isOwn(String? id) => id != null && known.contains(id);
  final onKnown = result.entries.where((e) => isOwn(e.from) || isOwn(e.to)).toSet();
  final gone = {
    for (final r in rows)
      if (r.goneAt != null) r.account.id: r.goneAt!,
  };
  final byId = {for (final m in named) m.id: m};
  // An account the person removed keeps its old entries, but nothing new appears on it.
  bool isLate(Entry e, String id) => gone[id] != null && byId[e.id]!.receivedAt.isAfter(gone[id]!);
  final entries = [
    for (final e in onKnown)
      if (![e.from, e.to].whereType<String>().where(known.contains).every((id) => isLate(e, id))) e,
  ];

  final cards = {
    for (final a in accounts)
      if (a.type == 'card') a.id,
  };
  // A balance of zero is almost always a field the bank left blank.
  final balances = [
    for (final e in entries)
      for (final s in e.stated)
        if (!cards.contains(s.account) && s.money.minor > 0) s.toJson(),
  ];

  final kept = {for (final e in entries) e.id};
  // Nothing is asked about an account the person removed, or about its entries. If it comes back, so do they.
  final onGone = {
    for (final e in entries)
      if ([e.from, e.to].any(gone.containsKey)) e.id,
  };
  bool isAboutGone(Question q) => switch (q) {
    MissingMoney(:final account) || PossibleReversal(:final account) => gone.containsKey(account),
    _ => _about(q).any(onGone.contains),
  };
  final unknown = result.entries.where(
    (e) =>
        !onKnown.contains(e) &&
        !(_reading(byId[e.id]!)?.isCash ?? false) &&
        !(e.to == null && _isShopRefund(_reading(byId[e.id]!)!)),
  );
  final saved = [for (final e in entries) _row(e, known, cards, byId)];
  final questions = [
    for (final q in _stillShared(result.questions, answeredParts))
      if (_about(q).every(kept.contains) && !isAboutGone(q))
        {'key': _questionKey(q), 'type': q.type, 'detail': q.toJson(), 'about': _about(q)},
    ..._newAccounts(unknown, byId, answeredAccounts, banks, _cardsBySender(entries, byId, accounts)),
    ..._closedCards(entries, rows, byId),
    ...limitKindQuestions(saved, {
      for (final r in rows)
        if (r.account.type == 'card' && r.closedAt == null && r.goneAt == null) r.account.id: r.limitKind,
    }),
    for (final i in result.ignored.where((i) => i.unclear))
      {
        'key': 'unclear:${i.message}',
        'type': 'unclear',
        'detail': {'message': i.message, 'why': i.why, ..._whereFrom(byId[i.message]!, accounts)},
      },
  ];
  final bills = _bills(named, accounts, gone);
  return Ledger._(saved, balances, [...questions, ..._dueDays(bills)], bills);
}

/// Asks once each time a card is closed, about the first purchase that arrives on it after that (CC23). The key holds
/// when it was closed, so once answered, later purchases go in without asking. The purchase counts either way.
List<Map<String, Object?>> _closedCards(List<Entry> entries, List<AccountRow> rows, Map<String, Message> byId) {
  final closed = {
    for (final r in rows)
      if (r.closedAt != null) r.account.id: r.closedAt!,
  };
  DateTime at(Entry e) => byId[e.id]!.receivedAt;
  final first = <String, Entry>{};
  for (final e in entries) {
    final card = e.from;
    if (e.kind != Kind.spend || card == null || closed[card] == null || !at(e).isAfter(closed[card]!)) continue;
    if (first[card] == null || at(e).isBefore(at(first[card]!))) first[card] = e;
  }
  return [
    for (final MapEntry(key: card, value: e) in first.entries)
      {
        'key': 'card_closed:$card:${_iso(closed[card]!)}',
        'type': 'card_closed',
        'detail': {'account': card, 'entry': e.id},
        'about': [e.id],
      },
  ];
}

/// Asks once for each card whose bills from email never say when they are due (CC4). The key is the card's, so a
/// later bill never asks again once the person answered. A bill the person typed is checked by the app.
List<Map<String, Object?>> _dueDays(List<Map<String, Object?>> bills) {
  final known = {
    for (final b in bills)
      if (b['due_on'] != null) b['card'],
  };
  final latest = <Object?, Map<String, Object?>>{};
  for (final b in bills) {
    final old = latest[b['card']];
    if (old == null || (b['billed_on']! as String).compareTo(old['billed_on']! as String) > 0) latest[b['card']] = b;
  }
  return [
    for (final b in latest.values)
      if (!known.contains(b['card']))
        {
          'key': 'bill_due:${b['card']}',
          'type': 'bill_due',
          'detail': {
            'card': b['card'],
            'billed_on': b['billed_on'],
            'amount_minor': b['amount_minor'],
            'currency': b['currency'],
          },
        },
  ];
}

/// A bill belongs to the one open card whose digits it shows. With none or two, it is left for the person to type.
List<Map<String, Object?>> _bills(List<Message> messages, List<Account> accounts, Map<String, DateTime> gone) {
  final rows = <String, Map<String, Object?>>{};
  for (final m in [...messages]..sort((a, b) => a.receivedAt.compareTo(b.receivedAt))) {
    if (m.result case final Bill bill) {
      final cards = accounts.where(
        (a) =>
            a.type == 'card' &&
            !gone.containsKey(a.id) &&
            a.tails.any((t) => t.endsWith(bill.cardTail) || bill.cardTail.endsWith(t)),
      );
      if (cards.length != 1) continue;
      // The newest message about the same bill wins.
      rows['${cards.single.id} ${dayText(bill.billedOn)} ${bill.total.currency}'] = {
        'card': cards.single.id,
        'billed_on': dayText(bill.billedOn),
        'due_on': bill.dueOn == null ? null : dayText(bill.dueOn!),
        'amount_minor': bill.total.minor,
        'minimum_minor': bill.minimum?.minor,
        'currency': bill.total.currency,
        'message': m.id,
      };
    }
  }
  return rows.values.toList();
}

Map<String, Object?> _row(Entry e, Set<String> known, Set<String> cards, Map<String, Message> byId) {
  String? own(String? id) => id != null && known.contains(id) ? id : null;
  final outside = [e.from, e.to].whereType<String>().where((id) => id.startsWith('ext:')).firstOrNull;
  final left = [
    for (final s in e.stated)
      if (cards.contains(s.account))
        {'account': s.account, 'minor': s.money.minor, 'currency': s.money.currency, if (s.named) 'named': true},
  ];
  return {
    'key': e.id,
    'kind': e.kind.code,
    'from_account': own(e.from),
    'to_account': own(e.to),
    'outside_tail': outside?.substring(4),
    'amount_minor': e.amount.minor,
    'currency': e.amount.currency,
    'taka_minor': e.taka,
    'taka_is_rough': e.isRough,
    'happened_at': e.at.toIso8601String(),
    'arrived_at': e.arrivedAt?.toIso8601String(),
    'party': e.party,
    'note': e.note,
    // What a card's bank said is left after this payment, for the card's page (CC21). Never money the person has.
    'card_left': left.isEmpty ? null : left,
    'messages': [
      for (final id in e.messages) {'message': id, 'tails': _tailsIn(byId[id]!)},
    ],
  };
}

/// A receipt paid in cash comes from the shop itself, so its sender says who was paid.
/// "SAMPLE CAFE" and "SAMPLE CAFE GULSHAN" are one shop: the word after it is a place, even one no list knows. So are
/// "SAMPLE CAFE 12" (a store number), and "SAMPLE CAFE Gulsh" beside "SAMPLE CAFE GULSHAN" (a place cut short), even
/// when "SAMPLE CAFE" alone is never seen (C31).
/// Only for shops. "RAHIM UDDIN" and "RAHIM UDDIN KHAN" are two people. When unsure, they stay apart: "SAMPLE" and
/// "SAMPLE DAIRY" are two shops of one brand, and so are two names the person gave different categories. [categories]
/// are the person's, by the shop's name in capitals.
// ponytail: one word at a time. A shop seen only with one place or number keeps it.
void _joinPlaces(List<Entry> entries, Map<String, String> categories) {
  final kinds = {Kind.spend, Kind.refund};
  final names = {
    for (final e in entries)
      if (kinds.contains(e.kind) && e.party != null) e.party!.toUpperCase(),
  };
  final place = RegExp(r'\s+(\p{L}{3,}|#?\d{1,5})$', unicode: true);
  // "GULSH" and "GULSHAN": one is the other cut short.
  bool cutShort(String a, String b) =>
      a != b && (a.length < b.length ? b.startsWith(a) : a.startsWith(b)) && (a.length < b.length ? a : b).length >= 4;
  for (final e in entries) {
    final party = e.party;
    if (!kinds.contains(e.kind) || party == null) continue;
    final word = place.firstMatch(party)?[1];
    // "PHARM" may be "PHARMACY" cut short, which is a business word too.
    if (word == null || _businessWords.any((w) => w.startsWith(word.toLowerCase()))) continue;
    final short = party.substring(0, party.length - word.length).trimRight();
    final (long, base) = (party.toUpperCase(), short.toUpperCase());
    final isOneWord = !base.contains(' ');
    final hasOtherCategory =
        categories[long] != null && categories[base] != null && categories[long] != categories[base];
    final sameCut = names.any(
      (n) => n.startsWith('$base ') && cutShort(n.substring(base.length + 1), word.toUpperCase()),
    );
    if (!isOneWord && !hasOtherCategory && (names.contains(base) || sameCut)) e.party = short;
  }
}

/// Words that name what a shop is, not where. "SAMPLE MART PHARMACY" is another shop than "SAMPLE MART".
const _businessWords = {
  'store', 'stores', 'shop', 'shopping', 'mart', 'supershop', 'super', 'market', 'mall', 'bazar', 'bazaar', //
  'pharmacy', 'pharma', 'dairy', 'food', 'foods', 'kabab', 'kebab', 'cafe', 'coffee', 'tea', 'restaurant', 'kitchen',
  'grill', 'bakery', 'bakers', 'sweets', 'pizza', 'burger', 'chicken', 'juice', 'grocery', 'express', 'plus', 'online',
  'ltd', 'limited', 'plc', 'enterprise', 'traders', 'house', 'center', 'centre', 'corner', 'hotel', 'fashion',
  'electronics', 'telecom', 'hospital', 'clinic', 'diagnostic', 'lab', 'salon', 'parlour', 'gym', 'books', 'outlet',
};

Message _withShop(Message m, BankNames banks) {
  final result = m.result;
  if (result is! Understood || result.reading.party != null || m.sender.isEmpty) return m;
  if (!result.reading.isCash && !_isShopRefund(result.reading)) return m;
  final reading = Reading.fromJson({...result.reading.toJson(), 'party': nameFor(m.sender, banks: banks)});
  return Message(id: m.id, channel: m.channel, sender: m.sender, receivedAt: m.receivedAt, result: Understood(reading));
}

/// A shop's own refund names no account, so it comes from the shop, as a receipt does.
bool _isShopRefund(Reading r) => r.kind == Kind.refund && r.fromTail == null && r.toTail == null && r.balance == null;

Reading? _reading(Message m) => switch (m.result) {
  Understood(:final reading) => reading,
  _ => null,
};

/// The last digits of every account the message shows, the person's own or not.
List<String> _tailsIn(Message m) => {?_reading(m)?.fromTail, ?_reading(m)?.toTail}.toList();

List<String> _about(Question q) => switch (q) {
  PossibleDuplicate(:final entries) || PossibleTransfer(:final entries) => entries,
  PossibleReversal(:final entries) || CheckReading(:final entries) => entries,
  PossiblePayback(:final entry) => [entry],
  SharedPayment(:final purchase, :final parts) => [purchase, ...parts],
  MissingMoney() => [],
};

/// Leaves out the parts that were answered. When one new part is left, it is an ordinary question about one person.
List<Question> _stillShared(List<Question> questions, Set<String> answered) => [
  for (final q in questions)
    if (q is SharedPayment)
      ...() {
        final parts = q.parts.where((id) => !answered.contains(id)).toList();
        if (parts.length > 1) return [SharedPayment(purchase: q.purchase, parts: parts)];
        return [
          for (final entry in parts) PossiblePayback(entry: entry, purchases: [q.purchase]),
        ];
      }()
    else
      q,
];

String _questionKey(Question q) => switch (q) {
  MissingMoney() => () {
    final j = q.toJson();
    return '${q.type}:${q.account}:${q.currency}:${j['after']}:${j['before']}:${q.minor}';
  }(),
  PossiblePayback(:final entry) => '${q.type}:$entry',
  CheckReading(:final entries, paidInBy: _?) => 'paid_in:${entries.single}',
  SharedPayment(:final purchase, :final parts) => '${q.type}:$purchase:${([...parts]..sort()).join(',')}',
  _ => '${q.type}:${([..._about(q)]..sort()).join(',')}',
};

/// Which message a question is about, for one the reader couldn't understand.
Map<String, Object?> _whereFrom(Message m, List<Account> accounts) {
  final account = accounts.where((a) => a.isSentBy(m.sender)).firstOrNull;
  return {'channel': m.channel, 'sender': m.sender, 'at': _iso(m.receivedAt), 'account': ?account?.id};
}

/// As JavaScript writes a time, to the thousandth of a second.
String _iso(DateTime at) =>
    DateTime.fromMillisecondsSinceEpoch(at.millisecondsSinceEpoch, isUtc: true).toIso8601String();

/// Cards and accounts that messages mention but the person has not added. Asked once each.
List<Map<String, Object?>> _newAccounts(
  Iterable<Entry> entries,
  Map<String, Message> byId,
  Set<String> answered,
  BankNames banks,
  Map<String, Set<String>> cardsBySender,
) {
  final seen = <String, _NewAccount>{};
  for (final e in entries) {
    final takesIn = const {Kind.moneyIn, Kind.transferIn, Kind.refund}.contains(e.kind) || e.from == null;
    final side = takesIn ? e.to : e.from;
    final tail = side == null ? '' : side.substring(4);
    // Two messages can tell about one payment, such as a bank's and a card's about a bill. Only the one that is about
    // this account says what it is.
    final own = e.messages.map((id) => byId[id]!).where((m) => _isAbout(m, tail)).firstOrNull ?? byId[e.id]!;
    final isCard = _isAbout(own, tail) && (_reading(own)?.isCard ?? false);
    final key = 'new_account:${tail.isNotEmpty ? tail : own.sender}';
    final found = seen[key] ??= _NewAccount(
      key,
      tail,
      own.sender,
      e.id,
      nameFor(own.sender, isCard: isCard, banks: banks),
      isCard,
    );
    found.messages += e.messages.length;
    // The app looks for this after someone pastes an SMS about an account it doesn't know yet.
    for (final id in e.messages) {
      if (byId[id]!.receivedAt.isAfter(byId[found.newest]!.receivedAt)) found.newest = id;
    }
    if (isCard && !found.isCard) {
      // one message may not say so
      found
        ..isCard = true
        ..name = nameFor(own.sender, isCard: true, banks: banks);
    }
  }
  return [
    for (final n in _joinEndings([...seen.values], answered, byId))
      n.toJson(sameSender: n.isCard ? cardsBySender[domainOf(n.sender)] ?? const {} : const {}),
  ];
}

/// The person's cards that each sender writes about. A new card from one of them may be the same card: the app asks.
Map<String, Set<String>> _cardsBySender(List<Entry> entries, Map<String, Message> byId, List<Account> accounts) {
  final cards = {
    for (final a in accounts)
      if (a.type == 'card') a.id: a,
  };
  final found = <String, Set<String>>{};
  for (final e in entries) {
    for (final card in [e.from, e.to].map((id) => cards[id]).whereType<Account>()) {
      for (final m in e.messages.map((id) => byId[id]!)) {
        if (card.tails.any((tail) => _isAbout(m, tail))) (found[domainOf(m.sender)] ??= {}).add(card.id);
      }
    }
  }
  return found;
}

/// Whether a message is about the account ending in [tail], and doesn't only name it as the other side.
bool _isAbout(Message m, String tail) {
  final reading = _reading(m);
  final own = reading?.direction == Direction.moneyOut ? reading?.fromTail : reading?.toTail;
  return own != null && own.isNotEmpty ? own.endsWith(tail) || tail.endsWith(own) : tail.isEmpty;
}

class _NewAccount {
  _NewAccount(this.key, this.tail, this.sender, this.newest, this.name, this.isCard);

  String key;
  final String tail;
  final String sender;
  int messages = 0;
  String newest;
  String name;
  bool isCard;

  Map<String, Object?> toJson({Set<String> sameSender = const {}}) => {
    'key': key,
    'type': 'new_account',
    'detail': {
      'tail': tail,
      'sender': sender,
      'messages': messages,
      'newest': newest,
      'name': name,
      'isCard': isCard,
      if (sameSender.isNotEmpty) 'sameSender': [...sameSender]..sort(),
    },
  };
}

/// Some messages show three digits of an account and others four. From one sender, "234" and "1234" are one account.
List<_NewAccount> _joinEndings(List<_NewAccount> found, Set<String> answered, Map<String, Message> byId) {
  final gone = <_NewAccount>{};
  for (final short in found) {
    final tail = short.tail;
    final fits = found.where(
      (n) =>
          tail.isNotEmpty &&
          n != short &&
          n.tail.length > tail.length &&
          n.tail.endsWith(tail) &&
          domainOf(n.sender) == domainOf(short.sender),
    );
    if (fits.length != 1) continue; // it could be either, so the person decides
    final long = fits.single;
    long.messages += short.messages;
    if (byId[short.newest]!.receivedAt.isAfter(byId[long.newest]!.receivedAt)) long.newest = short.newest;
    if (short.isCard && !long.isCard) {
      long
        ..isCard = true
        ..name = short.name;
    }
    // Someone who answered about it already isn't asked again.
    if (answered.contains(short.key) && !answered.contains(long.key)) long.key = short.key;
    gone.add(short);
  }
  return found.where((n) => !gone.contains(n)).toList();
}
