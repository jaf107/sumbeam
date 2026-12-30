import '../look/icons.dart';
import '../look/logos.dart';
import 'card_fee.dart';
import 'card_limit.dart';
import 'card_picture.dart';
import 'days.dart';
import 'taka.dart';

enum AccountKind {
  bank('Bank', AppIcon.bank),
  card('Card', AppIcon.card),
  mobileWallet('MFS', AppIcon.phone),
  cash('Cash', AppIcon.cash);

  const AccountKind(this.name, this.icon);

  final String name;
  final AppIcon icon;
}

/// What keeps an account's amount up to date.
enum UpdatedBy { email, sms, you }

class Account {
  const Account({
    required this.name,
    required this.kind,
    required this.amount,
    this.updatedBy = UpdatedBy.you,
    this.countedOn,
    this.wasCorrected = false,
    this.bill,
    this.isIslamic = false,
    this.fee,
    this.lockedBillOn,
    this.hasSkippedBill = false,
    this.messagesSay,
    this.key = '',
    this.firstName = '',
    this.endings = const [],
    this.merged = const [],
    this.found = Found.nowhere,
    this.hasPlainIcon = false,
    this.iconColour,
    this.closedOn,
    this.limit = CardLimit.none,
    this.picture = CardPicture.none,
  });

  final String name;

  /// Stays the same when the person changes the name. See [mark].
  final String key;

  /// The last digits its messages show, such as "1454". They tell two cards from one bank apart.
  final List<String> endings;

  /// Accounts the person merged into this one, without their amounts. Each keeps its own digits and first name.
  final List<Account> merged;

  /// How many messages were about this one, without those about the ones in [merged].
  final Found found;

  final AccountKind kind;

  /// In poisha. For a card this is what is owed, never the limit. Null until we know it.
  final int? amount;
  final UpdatedBy updatedBy;

  /// For cash: the day the person last counted it.
  final DateTime? countedOn;

  /// The person typed a different amount than the messages gave.
  final bool wasCorrected;

  /// A card's latest bill.
  final CardBill? bill;

  /// The person says so. What the bank adds is then halal profit, not interest.
  final bool isIslamic;

  /// The rule for a card's yearly fee. Null until the person adds one.
  final CardFee? fee;

  /// The day a bill came in a file that didn't open. Null when none waits.
  final DateTime? lockedBillOn;

  /// The person didn't want to type this month's bill in.
  final bool hasSkippedBill;

  /// Only on an account that was just found: how to tell which messages are about it.
  final MessagesSay? messagesSay;

  /// What it was called before the person renamed it. Empty when they never did.
  final String firstName;

  /// Which account this is, whatever it is called now.
  String get mark => key.isEmpty ? name : key;

  /// Itself and everything merged into it.
  List<Account> get parts => [this, ...merged];

  /// "Ending 1454", or "Ending 1454 and 3321" after a merge. Empty when no message shows any digits.
  String get endingText {
    final all = {for (final part in parts) ...part.endings};
    // "234" says nothing more beside "1234".
    final whole = [...all.where((e) => !all.any((o) => o.length > e.length && o.endsWith(e)))];
    if (whole.length < 2) return whole.isEmpty ? '' : 'Ending ${whole.single}';
    return 'Ending ${whole.take(whole.length - 1).join(', ')} and ${whole.last}';
  }

  /// Messages about it and about everything merged into it.
  Found get allFound => parts.fold(Found.nowhere, (sum, part) => sum + part.found);

  /// How to tell it apart from the others: "Ending 1454, in 14 emails".
  String get whichOne {
    final found = allFound.text;
    if (endingText.isEmpty) return found.isEmpty ? 'You added this' : 'Found in $found';
    return found.isEmpty ? endingText : '$endingText, in $found';
  }

  /// What is left of it once it is merged into another one.
  Account get asPart => Account(
    name: name,
    key: mark,
    firstName: firstName,
    endings: endings,
    found: found,
    kind: kind,
    amount: null,
    updatedBy: updatedBy,
    isIslamic: isIslamic,
    hasPlainIcon: hasPlainIcon,
    iconColour: iconColour,
    messagesSay: messagesSay,
  );

  /// The person wants the simple icon, even when we have the logo.
  final bool hasPlainIcon;

  /// The place in `logoColours` of the colour the person picked for the logo.
  final int? iconColour;

  /// The logo of its bank or MFS, if we have it.
  Logo? get ownLogo => kind == AccountKind.cash ? null : Logo.of(name) ?? Logo.of(firstName);

  /// The logo to show. Null when it has the simple icon.
  Logo? get logo => hasPlainIcon ? null : ownLogo;

  bool get isCard => kind == AccountKind.card;

  /// The day the person closed this card. Null while it is open (CC23).
  final DateTime? closedOn;

  bool get isClosed => closedOn != null;

  /// A card's limit and what is left of it (CC19, CC21). Never money the person has.
  final CardLimit limit;

  Account withLimit(CardLimit limit) => copyWith(limit: limit);

  /// The picture the person chose for a card (CC22).
  final CardPicture picture;

  /// A closed card that owes nothing. It leaves "You owe" for the "Closed cards" page.
  bool get isDone => isClosed && (amount ?? 0) == 0;

  /// Closed on [day], or open again when that is null.
  Account closedOnDay(DateTime? day) => Account(
    name: name,
    key: key,
    firstName: firstName,
    endings: endings,
    merged: merged,
    found: found,
    kind: kind,
    amount: amount,
    updatedBy: updatedBy,
    countedOn: countedOn,
    wasCorrected: wasCorrected,
    bill: bill,
    isIslamic: isIslamic,
    fee: fee,
    lockedBillOn: lockedBillOn,
    hasSkippedBill: hasSkippedBill,
    messagesSay: messagesSay,
    hasPlainIcon: hasPlainIcon,
    iconColour: iconColour,
    closedOn: day,
    limit: limit,
    picture: picture,
  );

  /// Found in the person's emails or SMS, not typed by them.
  bool get isFromMessages => updatedBy != UpdatedBy.you;

  /// What is still to pay now. Without a bill that is everything owed. Zero when the bill couldn't be read.
  int get toPay {
    final owed = amount ?? 0;
    if (!isCard || owed <= 0 || lockedBillOn != null || hasSkippedBill) return 0;
    final left = bill == null ? owed : bill!.amount - bill!.paid;
    return left.clamp(0, owed);
  }

  Account copyWith({
    int? amount,
    UpdatedBy? updatedBy,
    DateTime? countedOn,
    bool? wasCorrected,
    CardBill? bill,
    bool? isIslamic,
    String? name,
    String? key,
    String? firstName,
    List<String>? endings,
    List<Account>? merged,
    bool? hasPlainIcon,
    int? iconColour,
    CardLimit? limit,
    CardPicture? picture,
  }) => Account(
    name: name ?? this.name,
    key: key ?? this.key,
    firstName: firstName ?? this.firstName,
    endings: endings ?? this.endings,
    merged: merged ?? this.merged,
    found: found,
    kind: kind,
    amount: amount ?? this.amount,
    updatedBy: updatedBy ?? this.updatedBy,
    countedOn: countedOn ?? this.countedOn,
    wasCorrected: wasCorrected ?? this.wasCorrected,
    bill: bill ?? this.bill,
    isIslamic: isIslamic ?? this.isIslamic,
    fee: fee,
    lockedBillOn: lockedBillOn,
    hasSkippedBill: hasSkippedBill,
    messagesSay: messagesSay,
    hasPlainIcon: hasPlainIcon ?? this.hasPlainIcon,
    iconColour: iconColour ?? this.iconColour,
    closedOn: closedOn,
    limit: limit ?? this.limit,
    picture: picture ?? this.picture,
  );

  Account withFee(CardFee? fee) =>
      _withCardParts(fee: fee, bill: bill, lockedBillOn: lockedBillOn, hasSkippedBill: hasSkippedBill);

  /// A bill that was read or typed, so nothing is locked any more.
  Account withBill(CardBill bill) => _withCardParts(fee: fee, bill: bill);
  Account withLockedBill(DateTime arrivedOn) => _withCardParts(fee: fee, lockedBillOn: arrivedOn);
  Account withBillSkipped() => _withCardParts(fee: fee, hasSkippedBill: true);

  /// Owing money and having it are opposites, so an amount doesn't survive a change between a card and anything else.
  Account ofKind(AccountKind kind) => kind == this.kind
      ? this
      : Account(
          name: name,
          key: key,
          firstName: firstName,
          endings: endings,
          merged: merged,
          found: found,
          kind: kind,
          amount: isCard == (kind == AccountKind.card) ? amount : null,
          updatedBy: updatedBy,
          isIslamic: isIslamic,
          messagesSay: messagesSay,
          hasPlainIcon: hasPlainIcon,
          iconColour: iconColour,
          closedOn: closedOn,
          limit: kind == AccountKind.card ? limit : CardLimit.none,
          picture: kind == AccountKind.card ? picture : CardPicture.none,
        );

  /// Only a card has these. What is left out becomes empty.
  Account _withCardParts({CardFee? fee, CardBill? bill, DateTime? lockedBillOn, bool hasSkippedBill = false}) =>
      Account(
        name: name,
        key: key,
        firstName: firstName,
        endings: endings,
        merged: merged,
        found: found,
        kind: kind,
        amount: amount,
        updatedBy: updatedBy,
        countedOn: countedOn,
        wasCorrected: wasCorrected,
        isIslamic: isIslamic,
        fee: fee,
        bill: bill,
        lockedBillOn: lockedBillOn,
        hasSkippedBill: hasSkippedBill,
        messagesSay: messagesSay,
        hasPlainIcon: hasPlainIcon,
        iconColour: iconColour,
        closedOn: closedOn,
        limit: limit,
        picture: picture,
      );

  /// The line under the account's name in a list. What a card's bill needs comes before how many emails there were.
  String line(DateTime today) {
    final isAboutBill = isCard && (lockedBillOn != null || hasSkippedBill || toPay > 0 && bill != null);
    final says = amount == null || wasCorrected || isAboutBill || kind == AccountKind.cash ? detail(today) : '';
    if (says.isEmpty) return whichOne;
    return endingText.isEmpty ? says : '$endingText. $says';
  }

  /// How sure its amount is, or what its bill needs.
  String detail(DateTime today) {
    final (countedOn, bill) = (this.countedOn, this.bill);
    if (amount == null) return 'No amount yet';
    if (lockedBillOn != null) return 'The bill is here, but locked';
    if (hasSkippedBill) return 'Bill skipped';
    if (isCard && toPay == 0) return 'Nothing to pay yet';
    if (isCard) return bill == null ? 'No bill yet' : 'Due ${bill.dueOn.longName}';
    if (kind == AccountKind.cash && countedOn != null) {
      return countedOn == today ? 'Counted today' : 'Counted on ${countedOn.longName}';
    }
    if (wasCorrected) return 'You corrected this';
    return switch (updatedBy) {
      UpdatedBy.email => 'Matches the latest email',
      UpdatedBy.sms => 'Matches the latest SMS',
      UpdatedBy.you => 'You keep this up to date',
    };
  }
}

/// In how many messages an account was found.
class Found {
  const Found({this.emails = 0, this.sms = 0, this.messages = const []});

  static const nowhere = Found();

  final int emails;
  final int sms;

  /// Their ids, the latest first.
  final List<String> messages;

  Found operator +(Found other) =>
      Found(emails: emails + other.emails, sms: sms + other.sms, messages: [...messages, ...other.messages]);

  /// "14 emails". Empty when there are none.
  String get text => switch ((emails, sms)) {
    (0, 0) => '',
    (_, 0) => '$emails ${emails == 1 ? 'email' : 'emails'}',
    (0, _) => '$sms SMS',
    _ => '${emails + sms} messages',
  };
}

/// The last digits a message shows for an account, and who sends it.
class MessagesSay {
  const MessagesSay({required this.tail, required this.sender});

  final String tail;
  final String sender;
}

/// How a card's bill reached Sumbeam.
enum BillFrom {
  email,

  /// A locked file that the card's last four digits opened.
  lockedFile,

  /// The file stayed locked, so the person typed it.
  person,
}

class CardBill {
  const CardBill({
    required this.amount,
    this.minimum,
    required this.dueOn,
    required this.arrivedOn,
    this.paid = 0,
    this.from = BillFrom.email,
    this.isDueGuessed = false,
  });

  final int amount;

  /// The least the bank accepts. Null when we don't know it.
  final int? minimum;
  final DateTime dueOn;
  final DateTime arrivedOn;
  final int paid;
  final BillFrom from;

  /// The bill didn't say when it is due, so [dueOn] is the card's usual day or the bill's own day.
  final bool isDueGuessed;

  CardBill withPayment(int payment) => CardBill(
    amount: amount,
    minimum: minimum,
    dueOn: dueOn,
    arrivedOn: arrivedOn,
    paid: paid + payment,
    from: from,
    isDueGuessed: isDueGuessed,
  );

  String get progress => paid == 0 ? '' : '${showTaka(paid)} paid so far. ';
}
