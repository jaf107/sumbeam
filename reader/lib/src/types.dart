/// An amount in whole minor units (poisha, cents), never decimals.
class Money {
  const Money(this.minor, this.currency);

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

/// One email or SMS, as it arrived.
class Message {
  const Message({
    required this.id,
    required this.channel,
    required this.sender,
    required this.receivedAt,
    required this.text,
  });

  factory Message.fromJson(Map<String, Object?> json) => Message(
    id: json['id']! as String,
    channel: json['channel']! as String,
    sender: json['sender']! as String,
    receivedAt: DateTime.parse(json['receivedAt']! as String).toUtc(),
    text: json['text']! as String,
  );

  final String id;

  /// Open-ended on purpose: 'email', 'sms', and later 'statement' or 'voice'.
  final String channel;
  final String sender;
  final DateTime receivedAt;
  final String text;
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
enum Direction { moneyIn, moneyOut }

/// Everything one message says about a payment.
class Reading {
  Reading({
    required this.kind,
    required this.direction,
    required this.amount,
    required this.doubts,
    this.balance,
    this.fee,
    this.fromTail,
    this.toTail,
    this.party,
    this.note,
    this.printedAt,
    this.ref,
  });

  final Kind kind;
  final Direction direction;
  final Money amount;
  final Money? balance;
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

  /// Reasons a person should check this reading.
  final List<String> doubts;
}

/// The reader either understood a message, skipped it, or could not tell what it means.
sealed class ReadResult {
  const ReadResult();
}

class Understood extends ReadResult {
  const Understood(this.reading);

  final Reading reading;
}

/// Not a payment: a login code, a declined charge, an offer, a bill, or no amount at all.
class Ignored extends ReadResult {
  const Ignored(this.why);

  final String why;
}

/// Mentions money in a way the rules can't read. A person is asked, and nothing is guessed.
class Unclear extends ReadResult {
  const Unclear(this.why);

  final String why;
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
    List<String> texts(String key) => [...?(json[key] as List<Object?>?)?.cast<String>()];
    return Account(
      id: json['id']! as String,
      name: json['name']! as String,
      type: json['type']! as String,
      tails: texts('tails'),
      senders: texts('senders'),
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

  /// Names other institutions use for this one, such as "Trust Bank".
  final List<String> aliases;
}
