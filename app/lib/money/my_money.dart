import 'account.dart';
import 'coming_up.dart';
import 'entry.dart';
import 'investment.dart';

/// Everything the screens show. They don't care where it came from: made-up data, the phone or the server.
class MyMoney {
  const MyMoney({
    required this.today,
    required this.accounts,
    required this.entries,
    required this.comingUp,
    this.investments = const [],
    this.waitingInInbox = 0,
    this.waitingAmount = 0,
    this.problem,
    this.learned = const {},
  });

  final DateTime today;
  final List<Account> accounts;
  final List<Entry> entries;
  final List<ComingUp> comingUp;
  final List<Investment> investments;
  final int waitingInInbox;

  /// The money in unanswered questions. It isn't in any total yet, and the screens say so.
  final int waitingAmount;

  /// Something that stops entries from arriving, in the person's words. Null when all is well.
  final String? problem;

  /// The category the person last chose for a shop. New entries from there get the same one.
  final Map<String, String> learned;

  /// What the person has. Cards are left out: a card is money owed.
  int get have => accounts.where((a) => !a.isCard).fold(0, (sum, a) => sum + (a.amount ?? 0));

  /// Never part of [have], because investments can go down and can't be spent today.
  int get invested => investments.fold(0, (sum, i) => sum + i.value);

  /// For an entry made on this phone. The time makes it different from every other one.
  String get newId => 'phone-${DateTime.now().microsecondsSinceEpoch}-${entries.length}';

  Account? accountCalled(String name) => accounts.where((a) => a.name == name).firstOrNull;

  MyMoney copyWith({
    List<Account>? accounts,
    List<Entry>? entries,
    List<Investment>? investments,
    Map<String, String>? learned,
  }) => MyMoney(
    today: today,
    accounts: accounts ?? this.accounts,
    entries: entries ?? this.entries,
    comingUp: comingUp,
    investments: investments ?? this.investments,
    waitingInInbox: waitingInInbox,
    waitingAmount: waitingAmount,
    problem: problem,
    learned: learned ?? this.learned,
  );
}
