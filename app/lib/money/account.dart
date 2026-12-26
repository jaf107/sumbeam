enum AccountKind { bank, mobileWallet, cash, card }

class Account {
  const Account({required this.name, required this.kind, required this.amount});

  final String name;
  final AccountKind kind;

  /// In poisha. For a card this is what is owed, never the limit. Null until we know it.
  final int? amount;

  bool get isCard => kind == AccountKind.card;
}
