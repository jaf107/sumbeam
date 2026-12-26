import '../look/icons.dart';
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
    this.question,
    this.bill,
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

  /// Something about this account that waits in the Inbox, such as "৳640 not explained yet".
  final String? question;

  /// A card's latest bill.
  final CardBill? bill;

  bool get isCard => kind == AccountKind.card;

  /// What is still to pay now. Without a bill that is everything owed.
  int get toPay {
    final owed = amount ?? 0;
    if (!isCard || owed <= 0) return 0;
    final left = bill == null ? owed : bill!.amount - bill!.paid;
    return left.clamp(0, owed);
  }

  Account copyWith({int? amount, DateTime? countedOn, bool? wasCorrected, CardBill? bill}) => Account(
    name: name,
    kind: kind,
    amount: amount ?? this.amount,
    updatedBy: updatedBy,
    countedOn: countedOn ?? this.countedOn,
    wasCorrected: wasCorrected ?? this.wasCorrected,
    question: question,
    bill: bill ?? this.bill,
  );

  /// The line under the account's name.
  String detail(DateTime today) {
    final (countedOn, bill) = (this.countedOn, this.bill);
    if (amount == null) return 'No amount yet';
    if (question case final question?) return question;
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

  bool get needsAnswer => amount == null || question != null;
}

class CardBill {
  const CardBill({
    required this.amount,
    required this.minimum,
    required this.dueOn,
    required this.arrivedOn,
    this.paid = 0,
  });

  final int amount;

  /// The least the bank accepts.
  final int minimum;
  final DateTime dueOn;
  final DateTime arrivedOn;
  final int paid;

  CardBill withPayment(int payment) =>
      CardBill(amount: amount, minimum: minimum, dueOn: dueOn, arrivedOn: arrivedOn, paid: paid + payment);

  String get progress => paid == 0 ? '' : '${showTaka(paid)} paid so far. ';
}
