import '../look/icons.dart';
import 'taka.dart';

/// What an entry did to the person's money.
enum EntryKind {
  spent,
  income,

  /// Money moved between the person's own accounts, a card bill payment included. Never counts as spending or income.
  moved,
}

/// How an entry got into Sumbeam.
enum EntrySource { typed, email, sms, emailAndSms, noMessage }

/// What an entry has to do with interest. The Halal choice in Settings decides what that means for the totals.
enum Interest {
  /// The bank added it to an account.
  added,

  /// A card charged it.
  charged,

  /// The person gave interest away, so it is neither spending nor a move between own accounts.
  givenAway,
}

/// Money lent to someone or borrowed from someone. It is never spending or income, and neither is its return (T6).
///
/// Money out marked [lent] is a loan the person gave, and money in marked [lent] is that loan coming back. Money in
/// marked [borrowed] is a loan the person took, and money out marked [borrowed] is paying it back. Money out marked
/// [work] is a cost the office pays back (T12), and money in marked [work] is the office paying it.
enum Loan { lent, borrowed, work }

/// A fee, which is spending but no purchase.
enum Fee {
  /// A card's yearly fee, with its VAT.
  yearly,
  other,
}

/// What was paid in another currency, such as 60 dollars.
class Foreign {
  const Foreign(this.currency, this.minor);

  /// Three letters, such as "USD".
  final String currency;

  /// In cents, or whatever is a hundredth of it.
  final int minor;

  static const _signs = {'USD': 'US\$', 'EUR': '€', 'GBP': '£'};

  /// "US$60", "US$59.99" or "SGD 12".
  String get text {
    final whole = foreignDigits(minor - minor % 100);
    final cents = minor % 100 == 0 ? '' : '.${'${minor % 100}'.padLeft(2, '0')}';
    return '${_signs[currency] ?? '$currency '}$whole$cents';
  }
}

/// One part of a split entry, other than the part with the entry's own category (T13).
class Part {
  const Part(this.category, this.amount, {this.goesWith});

  final String category;

  /// In poisha, above zero.
  final int amount;

  /// The id of another entry this part belongs with. It changes no totals.
  final String? goesWith;

  Part copyWith({String? category, int? amount, Object? goesWith = _same}) => Part(
    category ?? this.category,
    amount ?? this.amount,
    goesWith: identical(goesWith, _same) ? this.goesWith : goesWith as String?,
  );
}

/// One real payment, however many messages told us about it.
class Entry {
  const Entry({
    required this.id,
    required this.kind,
    required this.day,
    required this.name,
    required this.category,
    required int amount,
    required this.account,
    this.toAccount,
    this.paidBack = 0,
    this.note = '',
    this.source = EntrySource.typed,
    this.messages = const [],
    this.wasExpected = false,
    this.interest,
    this.fee,
    this.labels = const [],
    this.foreign,
    this.isRough = false,
    this.loan,
    this.parts = const [],
    this.wholeOfSplit,
  }) : wholeAmount = amount;

  final String id;
  final EntryKind kind;
  final DateTime day;

  /// The shop or person, such as "Shwapno".
  final String name;
  final String category;

  /// In poisha, and never below zero. [kind] says which way the money went.
  final int wholeAmount;

  /// What friends gave back, so only the person's own share counts. For a loan: what came back of it so far.
  final int paidBack;

  /// What counts in every total. A loan's return arrives as an entry of its own, so the loan keeps its whole amount.
  int get amount => loan != null ? wholeAmount : wholeAmount - paidBack;

  /// Where the money came from or, for income, where it arrived.
  final String account;

  /// Only for money moved between the person's own accounts.
  final String? toAccount;
  final String note;
  final EntrySource source;

  /// Ids of the messages it was read from, the latest first.
  final List<String> messages;

  /// Money the person was waiting for. Coming up lists it under "Arrived this month".
  final bool wasExpected;

  /// Null for almost every entry.
  final Interest? interest;
  final Fee? fee;

  /// Why, across categories, such as "Sylhet trip". The person makes these up.
  final List<String> labels;

  /// What it cost in the shop's own currency. [amount] is what it cost in taka.
  final Foreign? foreign;

  /// The taka amount is worked out from the latest rate, until the card's bill in that currency is paid.
  final bool isRough;

  /// Null for almost every entry.
  final Loan? loan;

  /// The other parts when the person split it (T13). [category] holds what they leave of [amount].
  final List<Part> parts;

  bool get isSplit => parts.isNotEmpty;

  /// Set only on one part of a split shown alone, in a list of one category: the whole entry's amount.
  final int? wholeOfSplit;

  /// What [category] keeps of [amount]. Zero or less means the other parts are too much, so the Inbox asks.
  int get rest => amount - parts.fold(0, (sum, p) => sum + p.amount);

  bool get partsTooMuch => isSplit && rest <= 0;

  /// What counts in each category. Until the Inbox question about parts that are too much is answered, all of it
  /// counts in [category].
  List<(String, int)> get shares => !isSplit || partsTooMuch
      ? [(category, amount)]
      : [(category, rest), for (final p in parts) (p.category, p.amount)];

  /// What counts in [name], or zero.
  int shareIn(String name) => shares.where((s) => s.$1 == name).fold(0, (sum, s) => sum + s.$2);

  /// One entry for each part, each with its own category and amount, for totals and lists by category.
  List<Entry> get byShare => !isSplit || partsTooMuch
      ? [this]
      : [
          for (final (name, share) in shares)
            Entry(
              id: id,
              kind: kind,
              day: day,
              name: this.name,
              category: name,
              amount: share,
              account: account,
              note: note,
              source: source,
              messages: messages,
              labels: labels,
              foreign: foreign,
              isRough: isRough,
              wholeOfSplit: amount,
            ),
        ];

  /// "Family" or "Family, Travel".
  String get categories => [category, for (final p in parts) p.category].join(', ');

  /// The loan itself, not its return: money out that was lent, or money in that was borrowed.
  bool get isLoan => switch (loan) {
    Loan.lent || Loan.work => kind == EntryKind.spent,
    Loan.borrowed => kind == EntryKind.income,
    null => false,
  };

  /// What a list says instead of the category. Null when it isn't about a loan.
  String? get loanNote => switch ((loan, kind)) {
    (Loan.lent, EntryKind.income) => 'Paid back to you',
    (Loan.lent, _) => 'Lent, not spending',
    (Loan.borrowed, EntryKind.income) => 'Borrowed, not income',
    (Loan.borrowed, _) => 'You paid it back',
    (Loan.work, EntryKind.income) => 'Paid back by office',
    (Loan.work, _) => 'Work',
    (null, _) => null,
  };

  /// What is still owed of a loan.
  int get owed => isLoan ? wholeAmount - paidBack : 0;

  /// "৳7,500", or "~৳15,000" while it isn't final.
  String get amountText => '${isRough ? '~' : ''}${showTaka(amount)}';

  bool get wasTyped => source == EntrySource.typed;

  /// The name as it shows. A name the person typed is never changed.
  String get shownName => wasTyped ? name : showName(name);

  /// The payment that gave interest away. It left the person's accounts, so there is no second one.
  Entry asGivenAway() => Entry(
    id: id,
    kind: EntryKind.moved,
    day: day,
    name: name,
    category: 'Transfer',
    amount: wholeAmount,
    account: account,
    note: note,
    source: source,
    messages: messages,
    interest: Interest.givenAway,
    labels: labels,
    foreign: foreign,
    isRough: isRough,
  );

  /// Spending has no second account, so that one is dropped.
  Entry asSpending({required String category}) => Entry(
    id: id,
    kind: EntryKind.spent,
    day: day,
    name: name,
    category: category,
    amount: wholeAmount,
    account: account,
    note: note,
    source: source,
    messages: messages,
    labels: labels,
    foreign: foreign,
    isRough: isRough,
  );

  /// The same entry after its account got another name.
  Entry calling(String old, String name) => account != old && toAccount != old
      ? this
      : copyWith(account: account == old ? name : account, toAccount: toAccount == old ? name : toAccount);

  Entry copyWith({
    String? id,
    EntryKind? kind,
    DateTime? day,
    String? name,
    String? category,
    int? amount,
    int? paidBack,
    String? account,
    String? toAccount,
    String? note,
    EntrySource? source,
    Interest? interest,
    List<String>? labels,
    Object? loan = _same,
    List<Part>? parts,
  }) => Entry(
    id: id ?? this.id,
    kind: kind ?? this.kind,
    day: day ?? this.day,
    name: name ?? this.name,
    category: category ?? this.category,
    amount: amount ?? wholeAmount,
    paidBack: paidBack ?? this.paidBack,
    account: account ?? this.account,
    toAccount: toAccount ?? this.toAccount,
    note: note ?? this.note,
    source: source ?? this.source,
    messages: messages,
    wasExpected: wasExpected,
    interest: interest ?? this.interest,
    fee: fee,
    labels: labels ?? this.labels,
    foreign: foreign,
    // An amount the person typed is exact.
    isRough: isRough && (amount == null || amount == wholeAmount),
    loan: identical(loan, _same) ? this.loan : loan as Loan?,
    // Only spending that is not a loan can be split, so becoming anything else makes it one again.
    parts: (kind ?? this.kind) != EntryKind.spent || !identical(loan, _same) && loan != null
        ? const []
        : (parts ?? this.parts).where((p) => p.category != (category ?? this.category)).toList(),
  );
}

/// Says that a `copyWith` keeps a value as it is, because null takes it off.
const _same = Object();

/// Newest day first. Within a day, the entry added last comes first.
List<Entry> latestFirst(Iterable<Entry> entries) {
  final byDay = <DateTime, List<Entry>>{};
  for (final entry in entries.toList().reversed) {
    byDay.putIfAbsent(entry.day, () => []).add(entry);
  }
  final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
  return [for (final day in days) ...byDay[day]!];
}

/// The icon of a built-in category. `iconOf` in my_money.dart also knows those the person added.
AppIcon iconForCategory(String category) => switch (category) {
  'Food' => AppIcon.food,
  'Shopping' => AppIcon.shopping,
  'Bills' => AppIcon.bill,
  'Transport' => AppIcon.car,
  'Health' => AppIcon.heart,
  'Household' => AppIcon.home,
  'Fun' => AppIcon.ticket,
  'Gifts' => AppIcon.gift,
  'Family' => AppIcon.people,
  'Learning' => AppIcon.book,
  'Travel' => AppIcon.plane,
  'Donation' => AppIcon.giving,
  'Not sorted' => AppIcon.help,
  _ => AppIcon.tag,
};

/// "BLUE BIRD CAFE" and "blue bird cafe" show as "Blue Bird Cafe". The saved name stays as it was.
///
/// A name that already mixes cases is kept, unless part of it is shouted: "BLUE BIRD CAFE Uttara". A short all-capital
/// word without a vowel, such as "KFC", always stays.
String showName(String name) {
  final isMixed = name.contains(RegExp('[a-z]')) && name.contains(RegExp('[A-Z]'));
  if (isMixed && !_isPartlyShouted(name)) return name;
  return name.replaceAllMapped(_word, (match) {
    final word = match[0]!;
    if (isMixed && !_isCapitals(word)) return word;
    final isShort = RegExp(r'^[A-Z]{2,4}$').hasMatch(word) && !word.contains(_vowel);
    return isShort ? word : word[0].toUpperCase() + word.substring(1).toLowerCase();
  });
}

final _word = RegExp("[A-Za-z][A-Za-z']*");
final _vowel = RegExp('[AEIOUY]');

bool _isCapitals(String word) => word.length > 1 && word == word.toUpperCase();

/// One short word in capitals is an abbreviation, as in "ABC Store". A long one, or a few together, is shouting.
bool _isPartlyShouted(String name) {
  final capitals = [for (final match in _word.allMatches(name)) match[0]!].where(_isCapitals).toList();
  final needed = capitals.length > 1 ? 4 : 5;
  return capitals.any((word) => word.length >= needed && word.contains(_vowel));
}
