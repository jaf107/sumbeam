import '../look/icons.dart';
import '../look/logos.dart';
import 'card_fee.dart';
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
    this.hasPlainIcon = false,
    this.iconColour,
  });

  final String name;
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

  /// The person wants the simple icon, even when we have the logo.
  final bool hasPlainIcon;

  /// The place in `logoColours` of the colour the person picked for the logo.
  final int? iconColour;

  /// The logo of its bank or MFS, if we have it.
  Logo? get ownLogo => kind == AccountKind.cash ? null : Logo.of(name);

  /// The logo to show. Null when it has the simple icon.
  Logo? get logo => hasPlainIcon ? null : ownLogo;

  bool get isCard => kind == AccountKind.card;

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
    bool? hasPlainIcon,
    int? iconColour,
  }) => Account(
    name: name,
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
  );

  Account withFee(CardFee? fee) =>
      _withCardParts(fee: fee, bill: bill, lockedBillOn: lockedBillOn, hasSkippedBill: hasSkippedBill);

  /// A bill that was read or typed, so nothing is locked any more.
  Account withBill(CardBill bill) => _withCardParts(fee: fee, bill: bill);
  Account withLockedBill(DateTime arrivedOn) => _withCardParts(fee: fee, lockedBillOn: arrivedOn);
  Account withBillSkipped() => _withCardParts(fee: fee, hasSkippedBill: true);

  /// Only a card has these. What is left out becomes empty.
  Account _withCardParts({CardFee? fee, CardBill? bill, DateTime? lockedBillOn, bool hasSkippedBill = false}) =>
      Account(
        name: name,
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
      );

  /// The line under the account's name.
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
  });

  final int amount;

  /// The least the bank accepts. Null when we don't know it.
  final int? minimum;
  final DateTime dueOn;
  final DateTime arrivedOn;
  final int paid;
  final BillFrom from;

  CardBill withPayment(int payment) =>
      CardBill(amount: amount, minimum: minimum, dueOn: dueOn, arrivedOn: arrivedOn, paid: paid + payment, from: from);

  String get progress => paid == 0 ? '' : '${showTaka(paid)} paid so far. ';
}
