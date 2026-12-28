import '../money/account.dart';

/// Banks, card issuers and MFS in Bangladesh, so a person can pick a name instead of typing it. Each has a short
/// name people search by too. The most used come first, because the list starts with them.
///
/// Only the add and edit pages use this list. The reader never does, because it must work for any bank.
// ponytail: typed by hand from the Bangladesh Bank list in Dec 2026. Banks merge and rename, so check it each year.
const _banks = [
  ('BRAC Bank', ''),
  ('City Bank', ''),
  ('Dutch-Bangla Bank', 'dbbl'),
  ('Eastern Bank', 'ebl'),
  ('Islami Bank Bangladesh', 'ibbl'),
  ('Standard Chartered', 'scb'),
  ('Prime Bank', ''),
  ('Mutual Trust Bank', 'mtb'),
  ('AB Bank', ''),
  ('Agrani Bank', ''),
  ('Al-Arafah Islami Bank', 'aibl'),
  ('Bangladesh Krishi Bank', 'bkb'),
  ('Bank Alfalah', ''),
  ('Bank Asia', ''),
  ('BASIC Bank', ''),
  ('Bengal Commercial Bank', 'bcbl'),
  ('Citibank', ''),
  ('Citizens Bank', ''),
  ('Commercial Bank of Ceylon', ''),
  ('Community Bank Bangladesh', ''),
  ('Dhaka Bank', ''),
  ('Export Import Bank', 'exim'),
  ('First Security Islami Bank', 'fsibl'),
  ('Global Islami Bank', ''),
  ('Habib Bank', ''),
  ('HSBC', ''),
  ('ICB Islamic Bank', ''),
  ('IFIC Bank', ''),
  ('Jamuna Bank', ''),
  ('Janata Bank', ''),
  ('Meghna Bank', ''),
  ('Mercantile Bank', ''),
  ('Midland Bank', ''),
  ('Modhumoti Bank', ''),
  ('National Bank', 'nbl'),
  ('NCC Bank', ''),
  ('NRB Bank', ''),
  ('NRBC Bank', ''),
  ('One Bank', ''),
  ('Padma Bank', ''),
  ('Premier Bank', ''),
  ('Probashi Kallyan Bank', ''),
  ('Pubali Bank', ''),
  ('Rajshahi Krishi Unnayan Bank', 'rakub'),
  ('Rupali Bank', ''),
  ('SBAC Bank', ''),
  ('Shahjalal Islami Bank', 'sjibl'),
  ('Shimanto Bank', ''),
  ('Social Islami Bank', 'sibl'),
  ('Sonali Bank', ''),
  ('Southeast Bank', ''),
  ('Standard Bank', ''),
  ('State Bank of India', 'sbi'),
  ('Trust Bank', ''),
  ('Union Bank', ''),
  ('United Commercial Bank', 'ucb'),
  ('Uttara Bank', ''),
  ('Woori Bank', ''),
];

/// Card issuers that aren't banks.
const _otherCards = [('LankaBangla Finance', 'lbf')];

const _wallets = [
  ('bKash', ''),
  ('Nagad', ''),
  ('Rocket', 'dbbl'),
  ('Upay', 'ucb'),
  ('tap', ''),
  ('mCash', ''),
  ('OK Wallet', ''),
];

/// Words that tell no bank apart from another.
const _common = {'bank', 'finance', 'the', 'ltd', 'limited', 'plc', 'of'};

/// How many names the list shows at once.
const shownNames = 4;

List<(String, String)> _namesFor(AccountKind kind) => switch (kind) {
  AccountKind.bank => _banks,
  AccountKind.card => [..._banks, ..._otherCards],
  AccountKind.mobileWallet => _wallets,
  AccountKind.cash => const [],
};

List<String> _words(String text) => text.toLowerCase().split(RegExp('[^a-z0-9]+')).where((w) => w.isNotEmpty).toList();

/// Whether a typed word is the start of one of the name's own words, or its short name.
bool _fits(String word, (String, String) known) =>
    word == known.$2 || _words(known.$1).any((w) => !_common.contains(w) && w.startsWith(word));

/// The premium cards most banks give, most common first. Any other name is kept as typed.
const _cardTiers = [
  ('Visa Platinum', ''),
  ('Visa Signature', ''),
  ('Mastercard Titanium', ''),
  ('Mastercard World', ''),
  ('Visa Infinite', ''),
  ('Mastercard World Elite', ''),
  ('Amex Platinum', ''),
];

/// The names to show for what is typed, best first. With nothing typed, the most used ones.
List<String> knownNames(AccountKind kind, String typed) => _best(_namesFor(kind), typed);

/// The cards to show for what is typed, best first.
List<String> knownCards(String typed) => _best(_cardTiers, typed);

bool isKnownCard(String name) => _cardTiers.any((known) => known.$1 == name);

/// Five digits or more, in English or Bangla, look like an account or card number.
bool hasNumber(String text) => RegExp('[0-9\u09E6-\u09EF]').allMatches(text).length >= 5;

List<String> _best(List<(String, String)> all, String typed) {
  final words = _words(typed).where((w) => !_common.contains(w)).toList();
  if (words.isEmpty) return [for (final known in all.take(shownNames)) known.$1];
  final scored = [
    for (final known in all)
      if (words.where((w) => _fits(w, known)).length case final score when score > 0) (known.$1, score),
  ];
  // The best fit first, and among equal ones the most used.
  return [
    for (var score = words.length; score > 0; score--)
      for (final (name, s) in scored)
        if (s == score) name,
  ];
}

/// Whether the name is one of the list's, written the same way.
bool isKnownName(AccountKind kind, String name) => _namesFor(kind).any((known) => known.$1 == name);

/// What was typed besides the bank, such as "Visa Signature" in "BRAC Visa Signature".
String wordsBesides(String typed, String bank) {
  final known = _namesFor(AccountKind.card).firstWhere((k) => k.$1 == bank, orElse: () => (bank, ''));
  return typed
      .split(RegExp(r'\s+'))
      .where((word) => !_words(word).every((w) => _common.contains(w) || _fits(w, known)))
      .join(' ');
}
