import '../look/icons.dart';
import '../look/tone.dart';
import 'changes.dart';
import 'days.dart';
import 'entry.dart';
import 'my_money.dart';
import 'question.dart';
import 'taka.dart';

/// Money lent and borrowed (T6). A loan and its return are never spending or income, so only what is still owed shows.
extension Loans on MyMoney {
  /// What others still owe the person.
  int get owedToYou => _owed(Loan.lent);

  /// What the person still owes others.
  int get youOwe => _owed(Loan.borrowed);

  int _owed(Loan loan) => entries.where((e) => e.isLoan && e.loan == loan).fold(0, (sum, e) => sum + e.owed);

  /// Marks an entry as lent or borrowed, or takes that off with null. A loan starts with nothing paid back.
  MyMoney withLoan(Entry entry, Loan? loan) => withChanged(entry, entry.copyWith(loan: loan, paidBack: 0));

  /// Marks several entries: money out as lent, money in as borrowed. Moves between own accounts stay as they are.
  MyMoney withLoanFor(Iterable<Entry> chosen, Loan loan) {
    var next = this;
    for (final entry in chosen) {
      final fits = loan == Loan.lent ? entry.kind == EntryKind.spent : entry.kind == EntryKind.income;
      if (fits && entry.loan != loan) next = next.withLoan(entry, loan);
    }
    return next;
  }

  /// [payback] returns some or all of [loan]. It stops counting, and less is owed.
  MyMoney withPayback(Entry loan, Entry payback) => withChanged(
    payback,
    payback.copyWith(loan: loan.loan),
  ).withChanged(loan, loan.copyWith(paidBack: (loan.paidBack + payback.amount).clamp(0, loan.wholeAmount)));

  /// Entries that may be [loan] coming back, newest first: money the other way, on the day of the loan or later.
  List<Entry> paybacksFor(Entry loan) => latestFirst(entries.where((e) => _mayPayBack(loan, e)));
}

bool _mayPayBack(Entry loan, Entry other) =>
    loan.isLoan &&
    other.loan == null &&
    other.kind == (loan.kind == EntryKind.spent ? EntryKind.income : EntryKind.spent) &&
    !other.day.isBefore(loan.day);

/// The id of the question that asks whether [payback] returns a loan. The app asks it by itself.
String paybackQuestion(Entry payback) => 'payback:${payback.id}';

bool isPaybackQuestion(String id) => id.startsWith('payback:');

/// Asks about money from someone the person lent to, or to someone they borrowed from, when it fits what is owed.
///
/// [decided] are entries the person already said something about, so they are never asked about again.
List<Question> paybackQuestions(List<Entry> entries, {Set<String> decided = const {}}) {
  final loans = latestFirst(entries.where((e) => e.owed > 0)).reversed;
  final asked = <Question>[];
  for (final other in latestFirst(entries).reversed) {
    if (decided.contains(other.id) || other.wasTyped) continue;
    final loan = loans
        .where((l) => _mayPayBack(l, other) && _samePerson(l, other) && other.amount <= l.owed)
        .firstOrNull;
    if (loan != null) asked.add(_ask(loan, other));
  }
  return asked;
}

bool _samePerson(Entry a, Entry b) => _plain(a.name) == _plain(b.name);

String _plain(String name) => name.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();

Question _ask(Entry loan, Entry payback) {
  final isLent = loan.loan == Loan.lent;
  final who = loan.shownName;
  final isAll = payback.amount == loan.owed;
  return Question(
    id: paybackQuestion(payback),
    title: isLent ? 'Is $who paying back?' : 'Are you paying $who back?',
    short: isLent ? '$who paying back?' : 'Paying $who back?',
    icon: AppIcon.people,
    tone: Tone.moved,
    amount: showChange(isLent ? payback.amount : -payback.amount),
    when: payback.day.shortName,
    facts: [(AppIcon.calendar, payback.day.shortName), (AppIcon.wallet, payback.account)],
    account: payback.account,
    isLikely: isAll,
    waiting: payback.amount,
    holds: [payback],
    why: isLent
        ? 'You lent ${loan.shownName} ${showTaka(loan.owed)}'
        : 'You owe ${loan.shownName} ${showTaka(loan.owed)}',
    related: [Seen(AppIcon.people, loan.shownName, loan.day.shortName, showTaka(loan.owed), Tone.moved, loan.id)],
    answers: [
      Answer(
        'Yes, paid back',
        icon: AppIcon.back,
        tone: Tone.moved,
        effect: Effect.none,
        done: isAll ? 'All paid back' : '${showTaka(loan.owed - payback.amount)} still owed',
        adds: [payback.copyWith(loan: loan.loan)],
        change: EntryChange(loan.id, paidBack: payback.amount),
      ),
      Answer(
        isLent ? 'No, new money' : 'No, I paid',
        icon: AppIcon.close,
        tone: isLent ? Tone.income : Tone.spending,
        effect: isLent ? Effect.moreIncome : Effect.moreSpending,
        done: isLent ? 'Counted as money in' : 'Counted as spending',
        adds: [payback],
      ),
    ],
  );
}
