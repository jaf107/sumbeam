/// An amount in whole minor units (poisha, cents), never decimals.
class Money {
  const Money(this.minor, this.currency);

  factory Money.fromJson(Map<String, Object?> json) => Money(json['minor']! as int, json['currency']! as String);

  final int minor;
  final String currency;

  Map<String, Object?> toJson() => {'minor': minor, 'currency': currency};

  @override
  bool operator ==(Object other) => other is Money && other.minor == minor && other.currency == currency;

  @override
  int get hashCode => Object.hash(minor, currency);

  @override
  String toString() => '$currency $minor';
}

/// One email or SMS, and what the reader found in it. The text itself isn't here, because it is deleted after 90 days
/// while the entry stays.
class Message {
  const Message({
    required this.id,
    required this.channel,
    required this.sender,
    required this.receivedAt,
    required this.result,
  });

  factory Message.fromJson(Map<String, Object?> json) => Message(
    id: json['id']! as String,
    channel: json['channel']! as String,
    sender: json['sender']! as String,
    receivedAt: DateTime.parse(json['receivedAt']! as String).toUtc(),
    result: ReadResult.fromJson(json['result']! as Map<String, Object?>),
  );

  final String id;

  /// Open-ended on purpose: 'email', 'sms', and later 'statement' or 'voice'.
  final String channel;
  final String sender;
  final DateTime receivedAt;
  final ReadResult result;
}

/// What an entry is. [code] is the name the database uses.
enum Kind {
  spend('spend'),
  cashWithdrawal('cash_withdrawal'),
  cardPayment('card_payment'),
  transferOut('transfer_out'),
  transferIn('transfer_in'),
  moneyIn('money_in'),
  refund('refund'),

  /// Money moved between two of your own accounts. Only the matcher can tell.
  transfer('transfer');

  const Kind(this.code);

  final String code;
}

/// Whether money came in or went out.
enum Direction {
  moneyIn('in'),
  moneyOut('out');

  const Direction(this.code);

  final String code;
}

/// Everything one message says about a payment.
class Reading {
  Reading({
    required this.kind,
    required this.direction,
    required this.amount,
    required this.doubts,
    this.balance,
    this.balanceNamed = false,
    this.fee,
    this.fromTail,
    this.toTail,
    this.party,
    this.note,
    this.printedAt,
    this.ref,
    this.isCard = false,
    this.isCash = false,
    this.fromCash = false,
  });

  factory Reading.fromJson(Map<String, Object?> json) {
    Money? money(String key) => json[key] == null ? null : Money.fromJson(json[key]! as Map<String, Object?>);
    final printedAt = json['printedAt'] as String?;
    return Reading(
      kind: Kind.values.firstWhere((k) => k.code == json['kind']),
      direction: Direction.values.firstWhere((d) => d.code == json['direction']),
      amount: money('amount')!,
      balance: money('balance'),
      balanceNamed: json['balanceNamed'] == true,
      fee: money('fee'),
      fromTail: json['fromTail'] as String?,
      toTail: json['toTail'] as String?,
      party: json['party'] as String?,
      note: json['note'] as String?,
      printedAt: printedAt == null ? null : DateTime.parse(printedAt),
      ref: json['ref'] as String?,
      isCard: json['isCard'] == true,
      isCash: json['isCash'] == true,
      fromCash: json['fromCash'] == true,
      doubts: (json['doubts']! as List<Object?>).cast(),
    );
  }

  Map<String, Object?> toJson() => {
    'kind': kind.code,
    'direction': direction.code,
    'amount': amount.toJson(),
    'balance': ?balance?.toJson(),
    if (balanceNamed) 'balanceNamed': true,
    'fee': ?fee?.toJson(),
    'fromTail': ?fromTail,
    'toTail': ?toTail,
    'party': ?party,
    'note': ?note,
    'printedAt': ?printedAt?.toIso8601String(),
    'ref': ?ref,
    if (isCard) 'isCard': true,
    if (isCash) 'isCash': true,
    if (fromCash) 'fromCash': true,
    'doubts': doubts,
  };

  final Kind kind;
  final Direction direction;
  final Money amount;
  final Money? balance;

  /// The message wrote [balance]'s currency. A bare one is taken as taka, so it can't tell a card's dollar part apart.
  final bool balanceNamed;
  final Money? fee;

  /// Last visible digits of the account money left or reached.
  final String? fromTail;
  final String? toTail;

  /// The shop or person.
  final String? party;

  /// The remark on the transaction, such as the reason typed when sending money.
  final String? note;

  /// The date the bank printed. It can be the processing day, so it is kept apart from the arrival time.
  final DateTime? printedAt;
  final String? ref;

  /// The message is about a credit card.
  final bool isCard;

  /// A receipt that says it was paid in cash.
  final bool isCash;

  /// Cash the person paid into an account, so a move from Cash.
  final bool fromCash;

  /// Reasons a person should check this reading.
  final List<String> doubts;
}

/// The reader either understood a message, skipped it, or could not tell what it means.
sealed class ReadResult {
  const ReadResult();

  factory ReadResult.fromJson(Map<String, Object?> json) => switch (json['status']) {
    'read' => Understood(Reading.fromJson(json['reading']! as Map<String, Object?>)),
    'ignored' => Ignored(json['why']! as String),
    'bill' => Bill.fromJson(json['bill']! as Map<String, Object?>),
    _ => Unclear(json['why']! as String),
  };

  Map<String, Object?> toJson();
}

class Understood extends ReadResult {
  const Understood(this.reading);

  final Reading reading;

  @override
  Map<String, Object?> toJson() => {'status': 'read', 'reading': reading.toJson()};
}

/// Not a payment: a login code, a declined charge, an offer, a bill, or no amount at all.
class Ignored extends ReadResult {
  const Ignored(this.why);

  final String why;

  @override
  Map<String, Object?> toJson() => {'status': 'ignored', 'why': why};
}

/// A card's bill: what is owed on it, and by when. It is no payment, so it makes no entry.
class Bill extends ReadResult {
  const Bill({required this.cardTail, required this.total, required this.billedOn, this.minimum, this.dueOn});

  factory Bill.fromJson(Map<String, Object?> json) {
    DateTime? day(String key) => json[key] == null ? null : DateTime.parse(json[key]! as String);
    return Bill(
      cardTail: json['cardTail']! as String,
      total: Money.fromJson(json['total']! as Map<String, Object?>),
      minimum: json['minimum'] == null ? null : Money.fromJson(json['minimum']! as Map<String, Object?>),
      billedOn: day('billedOn')!,
      dueOn: day('dueOn'),
    );
  }

  final String cardTail;
  final Money total;
  final Money? minimum;

  /// Days only, as "2027-01-15".
  final DateTime billedOn;
  final DateTime? dueOn;

  @override
  Map<String, Object?> toJson() => {
    'status': 'bill',
    'bill': {
      'cardTail': cardTail,
      'total': total.toJson(),
      'minimum': ?minimum?.toJson(),
      'billedOn': dayText(billedOn),
      'dueOn': ?(dueOn == null ? null : dayText(dueOn!)),
    },
  };
}

String dayText(DateTime day) => day.toIso8601String().substring(0, 10);

/// Mentions money in a way the rules can't read. A person is asked, and nothing is guessed.
class Unclear extends ReadResult {
  const Unclear(this.why);

  final String why;

  @override
  Map<String, Object?> toJson() => {'status': 'unclear', 'why': why};
}

class Account {
  const Account({
    required this.id,
    required this.name,
    required this.type,
    this.tails = const [],
    this.senders = const [],
    this.aliases = const [],
  });

  factory Account.fromJson(Map<String, Object?> json) {
    List<String> all(String key) => [...?(json[key] as List<Object?>?)?.cast<String>()];
    // A blank tail or name would match every message, so it says nothing.
    List<String> texts(String key) => [...all(key).where((t) => t.trim().isNotEmpty)];
    return Account(
      id: json['id']! as String,
      name: json['name']! as String,
      type: json['type']! as String,
      tails: texts('tails'),
      senders: all('senders'),
      aliases: texts('aliases'),
    );
  }

  final String id;
  final String name;

  /// 'cash', 'bank', 'wallet', 'card', 'savings', 'loan' or 'investment'.
  final String type;

  /// Last digits as banks print them. Some print three digits, others four.
  final List<String> tails;

  /// Used when a message names no account, as wallets do.
  final List<String> senders;

  /// Whether a message from [sender] is from this account. A blank sender, as a pasted SMS has, claims only messages
  /// that have no sender either, never one from a named sender.
  bool isSentBy(String sender) {
    final from = sender.trim().toLowerCase();
    return senders.any((s) => s.trim().isEmpty ? from.isEmpty : from.contains(s.trim().toLowerCase()));
  }

  /// Names other institutions use for this one, such as "Trust Bank".
  final List<String> aliases;
}
