import '../money/account.dart';

/// Where the money is: all banks together, all mobile wallets together, and cash.
class Place {
  const Place({required this.name, required this.inSentence, required this.amount});

  final String name;
  final String inSentence;

  /// Null when an account's amount isn't known yet.
  final int? amount;
}

/// What the person has. Cards are left out: a card is money owed.
int totalHave(List<Account> accounts) => accounts.where((a) => !a.isCard).fold(0, (sum, a) => sum + (a.amount ?? 0));

List<Place> placesFor(List<Account> accounts) => [
  ..._places(accounts, AccountKind.bank, 'Banks', 'banks'),
  ..._places(accounts, AccountKind.mobileWallet, 'MFS', 'MFS'),
  ..._places(accounts, AccountKind.cash, 'Cash', 'cash'),
];

List<Place> _places(List<Account> accounts, AccountKind kind, String name, String inSentence) {
  final here = accounts.where((a) => a.kind == kind);
  final known = here.where((a) => a.amount != null).toList();
  final onlyBank = kind == AccountKind.bank && here.length == 1 ? here.first.name : null;
  return [
    if (known.isNotEmpty)
      Place(
        name: onlyBank ?? name,
        inSentence: onlyBank ?? inSentence,
        amount: known.fold(0, (sum, a) => sum! + a.amount!),
      ),
    // Shown separately with an "Add" button, so the total never hides that something is missing.
    for (final account in here.where((a) => a.amount == null))
      Place(name: account.name, inSentence: account.name, amount: null),
  ];
}

/// "In banks, MFS and cash"
String whereSentence(List<Place> places) {
  final names = [
    for (final place in places)
      if (place.amount != null) place.inSentence,
  ];
  if (names.isEmpty) return 'In no accounts yet';
  if (names.length == 1) return 'In ${names.single}';
  return 'In ${names.take(names.length - 1).join(', ')} and ${names.last}';
}
