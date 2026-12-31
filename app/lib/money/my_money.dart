import '../look/icons.dart';
import '../settings/settings.dart';
import 'account.dart';
import 'categories.dart' as built_in;
import 'coming_up.dart';
import 'entry.dart';
import 'expected.dart';
import 'investment.dart';
import 'make_id.dart';
import 'monthly_bill.dart';
import 'question.dart';
import 'quiet.dart';
import 'source.dart';
import 'taka.dart';
import 'statement.dart';
import 'trips.dart';

/// Everything the screens show. They don't care where it came from: made-up data, the phone or the server.
class MyMoney {
  const MyMoney({
    required this.today,
    required this.accounts,
    required this.entries,
    this.bills = const [],
    this.expected = const [],
    this.asksAgainOn = const {},
    this.investments = const [],
    this.questions = const [],
    this.sources = const [],
    this.settings = const Settings(),
    this.learned = const {},
    this.statements = const [],
  });

  /// Someone new: nothing but cash, which everyone has.
  factory MyMoney.forNewPerson(DateTime today) => MyMoney(
    today: today,
    accounts: const [Account(name: 'Cash', kind: AccountKind.cash, amount: null)],
    entries: const [],
  );

  final DateTime today;
  final List<Account> accounts;
  final List<Entry> entries;

  /// Every month. A card's bill and an investment's instalment are not here: they come from the card and the
  /// investment. See `coming_up.dart`, which puts everything together.
  final List<MonthlyBill> bills;
  final List<Expected> expected;

  /// "Not yet" to a question about late money. Sumbeam asks about it again on this day.
  final Map<String, DateTime> asksAgainOn;
  final List<Investment> investments;

  /// Answered ones too, because an answer can be taken back.
  final List<Question> questions;

  final List<Source> sources;
  final Settings settings;

  /// The category the person last chose for a shop. New entries from there get the same one.
  final Map<String, String> learned;

  /// Card statements that came as a PDF, the newest first (CC18).
  final List<CardStatement> statements;

  /// Stopped, so entries from it no longer arrive. One that the person turned off is no problem.
  Source? get problem => sources.where((s) => s.state.needsPerson).firstOrNull;

  /// One that was never connected counts as turned off.
  Source sourceOf(SourceKind kind) =>
      sources.where((s) => s.kind == kind).firstOrNull ?? Source(kind: kind, state: SourceState.turnedOff);

  List<String> get categories => [...built_in.categories, ...settings.ownCategories];

  /// Kinds of money in.
  /// A kind the person added before it was built in shows once.
  List<String> get incomeKinds {
    final builtIn = {for (final kind in built_in.incomeKinds.keys) kind.toLowerCase()};
    return [...built_in.incomeKinds.keys, ...settings.ownIncomeKinds.where((k) => !builtIn.contains(k.toLowerCase()))];
  }

  /// The icon of a category, or of a label.
  AppIcon iconOf(String name) => settings.ownIcons[name] ?? iconForCategory(name);
  AppIcon iconOfKind(String kind) => built_in.incomeKinds[kind] ?? settings.ownIcons[kind] ?? AppIcon.plus;

  AppIcon iconFor(Entry entry) => switch (entry.kind) {
    EntryKind.spent => entry.isSplit && entry.wholeOfSplit == null ? AppIcon.split : iconOf(entry.category),
    EntryKind.income => iconOfKind(entry.name),
    EntryKind.moved => entry.interest == Interest.givenAway ? AppIcon.gift : AppIcon.swap,
  };

  /// What the person has. Cards are left out: a card is money owed.
  int get have => accounts.where((a) => !a.isCard).fold(0, (sum, a) => sum + (a.amount ?? 0));

  /// Never part of [have], because investments can go down and can't be spent today.
  int get invested => investments.fold(0, (sum, i) => sum + i.value);

  /// Where money most likely comes in: the first bank account, or else the first account that isn't a card.
  String get mainAccount {
    final own = accounts.where((a) => !a.isCard);
    return (own.where((a) => a.kind == AccountKind.bank).firstOrNull ?? own.firstOrNull)?.name ?? 'Cash';
  }

  /// For an entry made on this phone.
  String get newId => makeId();

  /// What waits for an answer, day by day. Accounts that were just found are asked about in the setup list instead.
  List<Question> get openQuestions => [...allOpenQuestions.where((q) => q.foundAccount == null)];

  /// The entry an answer would change may be deleted by now. Then that answer is left out.
  List<Question> get allOpenQuestions {
    final ids = {for (final entry in entries) entry.id};
    bool works(Answer answer) => answer.change == null || ids.contains(answer.change!.entryId);
    return [
      for (final question in questions)
        if (!question.isAnswered && (settings.isHalal || !question.isOnlyForHalal) && question.answers.any(works))
          question.answers.every(works) ? question : question.withAnswers([...question.answers.where(works)]),
    ];
  }

  /// Three things no message ever tells, so Sumbeam asks: a missing amount, a fund's worth and the cash in hand.
  List<Account> get withoutAmount => [...accounts.where((a) => a.amount == null)];

  /// A bill came in a file that didn't open.
  List<Account> get withLockedBill => [...accounts.where((a) => a.lockedBillOn != null)];

  List<Investment> get worthToCheck => [
    for (final one in investments)
      if (settings.asksWorth &&
          !one.isFinished &&
          one.kind != InvestmentKind.hasEnd &&
          _isOlder(one.checkedOn, days: 30))
        one,
  ];

  Account? get cashToCount => accounts
      .where(
        (a) =>
            settings.asksAboutCash && a.kind == AccountKind.cash && a.amount != null && _isOlder(a.countedOn, days: 7),
      )
      .firstOrNull;

  bool _isOlder(DateTime? day, {required int days}) => day != null && today.difference(day).inDays >= days;

  /// What is only done once isn't counted. See `setup_left.dart`.
  int get waitingInInbox =>
      sources.where((s) => s.state.needsPerson).length +
      quietSources(today).length +
      openQuestions.length +
      withLockedBill.length +
      worthToCheck.length +
      lateToAsk.length +
      (tripToAsk == null ? 0 : 1) +
      (cashToCount == null ? 0 : 1);

  /// The money in open questions, such as "৳21,700". It isn't in any total yet, and the screens say so.
  String get waitingText {
    final open = openQuestions;
    final amount = open.fold(0, (sum, q) => sum + (q.waiting ?? 0));
    if (amount == 0) return '';
    return showTaka(amount) + (open.any((q) => q.waiting == null) ? ' or more' : '');
  }

  /// Such as "৳640 not explained yet". Null when nothing about this account waits.
  String? noteFor(Account account) =>
      openQuestions.where((q) => q.account == account.name && q.accountNote != null).firstOrNull?.accountNote;

  Account? accountCalled(String name) => accounts.where((a) => a.name == name).firstOrNull;

  MyMoney copyWith({
    List<Account>? accounts,
    List<Entry>? entries,
    List<MonthlyBill>? bills,
    List<Expected>? expected,
    Map<String, DateTime>? asksAgainOn,
    List<Investment>? investments,
    Map<String, String>? learned,
    List<Question>? questions,
    List<Source>? sources,
    Settings? settings,
    List<CardStatement>? statements,
  }) => MyMoney(
    today: today,
    accounts: accounts ?? this.accounts,
    entries: entries ?? this.entries,
    bills: bills ?? this.bills,
    expected: expected ?? this.expected,
    asksAgainOn: asksAgainOn ?? this.asksAgainOn,
    investments: investments ?? this.investments,
    questions: questions ?? this.questions,
    sources: sources ?? this.sources,
    settings: settings ?? this.settings,
    learned: learned ?? this.learned,
    statements: statements ?? this.statements,
  );
}
