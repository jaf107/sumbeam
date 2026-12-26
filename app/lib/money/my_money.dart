import '../settings/settings.dart';
import 'account.dart';
import 'categories.dart' as built_in;
import 'coming_up.dart';
import 'entry.dart';
import 'investment.dart';
import 'question.dart';
import 'source.dart';
import 'taka.dart';

/// Everything the screens show. They don't care where it came from: made-up data, the phone or the server.
class MyMoney {
  const MyMoney({
    required this.today,
    required this.accounts,
    required this.entries,
    required this.comingUp,
    this.investments = const [],
    this.questions = const [],
    this.sources = const [],
    this.settings = const Settings(),
    this.learned = const {},
  });

  /// Someone new: nothing but cash, which everyone has.
  factory MyMoney.forNewPerson(DateTime today) => MyMoney(
    today: today,
    accounts: const [Account(name: 'Cash', kind: AccountKind.cash, amount: null)],
    entries: const [],
    comingUp: const [],
  );

  final DateTime today;
  final List<Account> accounts;
  final List<Entry> entries;
  final List<ComingUp> comingUp;
  final List<Investment> investments;

  /// Answered ones too, because an answer can be taken back.
  final List<Question> questions;

  final List<Source> sources;
  final Settings settings;

  /// The category the person last chose for a shop. New entries from there get the same one.
  final Map<String, String> learned;

  /// Stopped or half set up, so entries from it no longer arrive. One that the person turned off is no problem.
  Source? get problem => sources.where((s) => s.state.needsPerson).firstOrNull;

  /// One that was never connected counts as turned off.
  Source sourceOf(SourceKind kind) =>
      sources.where((s) => s.kind == kind).firstOrNull ?? Source(kind: kind, state: SourceState.turnedOff);

  List<String> get categories => [...built_in.categories, ...settings.ownCategories];

  /// What the person has. Cards are left out: a card is money owed.
  int get have => accounts.where((a) => !a.isCard).fold(0, (sum, a) => sum + (a.amount ?? 0));

  /// Never part of [have], because investments can go down and can't be spent today.
  int get invested => investments.fold(0, (sum, i) => sum + i.value);

  /// For an entry made on this phone. The time makes it different from every other one.
  String get newId => 'phone-${DateTime.now().microsecondsSinceEpoch}-${entries.length}';

  /// The entry an answer would change may be deleted by now. Then that answer is left out.
  List<Question> get openQuestions {
    final ids = {for (final entry in entries) entry.id};
    bool works(Answer answer) => answer.change == null || ids.contains(answer.change!.entryId);
    return [
      for (final question in questions)
        if (!question.isAnswered && question.answers.any(works))
          question.answers.every(works) ? question : question.withAnswers([...question.answers.where(works)]),
    ];
  }

  /// Three things no message ever tells, so Sumbeam asks: a missing amount, a fund's worth and the cash in hand.
  List<Account> get withoutAmount => [...accounts.where((a) => a.amount == null)];

  List<Investment> get worthToCheck => [
    for (final one in investments)
      if (settings.asksWorth && one.kind != InvestmentKind.hasEnd && _isOlder(one.checkedOn, days: 30)) one,
  ];

  Account? get cashToCount => accounts
      .where(
        (a) =>
            settings.asksAboutCash && a.kind == AccountKind.cash && a.amount != null && _isOlder(a.countedOn, days: 7),
      )
      .firstOrNull;

  bool _isOlder(DateTime? day, {required int days}) => day != null && today.difference(day).inDays >= days;

  int get waitingInInbox =>
      sources.where((s) => s.state.needsPerson).length +
      openQuestions.length +
      withoutAmount.length +
      worthToCheck.length +
      (cashToCount == null ? 0 : 1);

  /// The money in open questions, such as "৳21,700". It isn't in any total yet, and the screens say so.
  String get waitingText {
    final open = openQuestions;
    final amount = open.fold(0, (sum, q) => sum + (q.waiting ?? 0));
    if (amount == 0) return '';
    return showTaka(amount) + (open.any((q) => q.waiting == null) ? ' or more' : '');
  }

  /// Such as "৳640 not explained yet". Null when nothing about this account waits.
  String? noteFor(Account account) => openQuestions.where((q) => q.account == account.name).firstOrNull?.accountNote;

  Account? accountCalled(String name) => accounts.where((a) => a.name == name).firstOrNull;

  MyMoney copyWith({
    List<Account>? accounts,
    List<Entry>? entries,
    List<Investment>? investments,
    Map<String, String>? learned,
    List<Question>? questions,
    List<Source>? sources,
    Settings? settings,
  }) => MyMoney(
    today: today,
    accounts: accounts ?? this.accounts,
    entries: entries ?? this.entries,
    comingUp: comingUp,
    investments: investments ?? this.investments,
    questions: questions ?? this.questions,
    sources: sources ?? this.sources,
    settings: settings ?? this.settings,
    learned: learned ?? this.learned,
  );
}
