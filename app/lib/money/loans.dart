import 'dart:math';

import '../look/icons.dart';
import '../look/tone.dart';
import 'changes.dart';
import 'days.dart';
import 'entry.dart';
import 'my_money.dart';
import 'question.dart';
import 'taka.dart';

/// Money lent and borrowed (T6), and work costs the office pays back (T12). A loan and its return are never spending or
/// income, so only what is still owed shows.
extension Loans on MyMoney {
  /// What others still owe the person.
  int get owedToYou => _owed(Loan.lent);

  /// What the person still owes others.
  int get youOwe => _owed(Loan.borrowed);

  /// What the office still owes for work costs.
  int get officeOwes => _owed(Loan.work);

  int _owed(Loan loan) => entries.where((e) => e.isLoan && e.loan == loan).fold(0, (sum, e) => sum + e.owed);

  /// Marks an entry as lent or borrowed, or takes that off with null. A loan starts with nothing paid back.
  MyMoney withLoan(Entry entry, Loan? loan) => withChanged(entry, entry.copyWith(loan: loan, paidBack: 0));

  /// Marks several entries: money out as lent or work, money in as borrowed. Moves between own accounts stay as they are.
  MyMoney withLoanFor(Iterable<Entry> chosen, Loan loan) {
    var next = this;
    for (final entry in chosen) {
      final fits = loan == Loan.borrowed ? entry.kind == EntryKind.income : entry.kind == EntryKind.spent;
      if (fits && entry.loan != loan) next = next.withLoan(entry, loan);
    }
    return next;
  }

  /// [payback] returns some or all of [loan]. It stops counting, and less is owed. What the office pays beyond one work
  /// cost pays its other costs, oldest first.
  MyMoney withPayback(Entry loan, Entry payback) {
    var next = withChanged(payback, payback.copyWith(loan: loan.loan));
    for (final (cost, part) in _fills(entries, loan, payback)) {
      next = next.withChanged(cost, cost.copyWith(paidBack: cost.paidBack + part));
    }
    return next;
  }

  /// Entries that may be [loan] coming back, newest first: money the other way, on the day of the loan or later. For
  /// work, only what the office owes in all, so no money is lost.
  List<Entry> paybacksFor(Entry loan) => latestFirst(
    entries.where((e) => _mayPayBack(loan, e) && (loan.loan != Loan.work || e.amount <= _officeOwesOn(entries, e))),
  );

  /// Turns a work cost the office paid only part of into spending of the rest, on the cost's own day.
  MyMoney withRestSpent(Entry cost) => withChanged(cost, cost.copyWith(loan: null));
}

/// What the office owes for work costs from [payback]'s day or before.
int _officeOwesOn(List<Entry> entries, Entry payback) => _workOwed(entries, payback).fold(0, (sum, e) => sum + e.owed);

/// Work costs still owed from [payback]'s day or before, oldest first.
Iterable<Entry> _workOwed(List<Entry> entries, Entry payback) =>
    latestFirst(entries.where((e) => e.loan == Loan.work && e.owed > 0 && !e.day.isAfter(payback.day))).reversed;

/// How much of [payback] goes to each cost: [first] first, then for work the office's other costs, oldest first.
List<(Entry, int)> _fills(List<Entry> entries, Entry first, Entry payback) {
  final order = [first, if (first.loan == Loan.work) ..._workOwed(entries, payback).where((e) => e.id != first.id)];
  var left = payback.amount;
  final fills = <(Entry, int)>[];
  for (final cost in order) {
    final part = min(left, cost.owed);
    if (part > 0) fills.add((cost, part));
    left -= part;
  }
  return fills;
}

bool _mayPayBack(Entry loan, Entry other) =>
    loan.isLoan &&
    other.loan == null &&
    other.kind == (loan.kind == EntryKind.spent ? EntryKind.income : EntryKind.spent) &&
    !other.day.isBefore(loan.day);

/// The id of the question that asks whether [payback] returns a loan. The app asks it by itself.
String paybackQuestion(Entry payback) => 'payback:${payback.id}';

bool isPaybackQuestion(String id) => id.startsWith('payback:');

/// Asks about money from someone the person lent to, or to someone they borrowed from, when it fits what is owed. Money
/// in that is no more than what the office owes may be the office paying back. A loan's question comes first.
///
/// [decided] are entries the person already said something about, so they are never asked about again. [notOffice] are
/// money in the person gave a kind, such as Salary or Gift, so the office isn't asked about.
List<Question> paybackQuestions(
  List<Entry> entries, {
  Set<String> decided = const {},
  Set<String> notOffice = const {},
}) {
  final loans = latestFirst(entries.where((e) => e.owed > 0)).reversed;
  final asked = <Question>[];
  for (final other in latestFirst(entries).reversed) {
    if (decided.contains(other.id) || other.wasTyped) continue;
    final loan =
        loans
            .where(
              (l) => l.loan != Loan.work && _mayPayBack(l, other) && _samePerson(l, other) && other.amount <= l.owed,
            )
            .firstOrNull ??
        loans
            .where(
              (l) =>
                  l.loan == Loan.work &&
                  !notOffice.contains(other.id) &&
                  other.interest == null &&
                  _mayPayBack(l, other) &&
                  other.amount <= _officeOwesOn(entries, other),
            )
            .firstOrNull;
    if (loan == null) continue;
    asked.add(loan.loan == Loan.work ? _askOffice(entries, loan, other) : _ask(loan, other));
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

Question _askOffice(List<Entry> entries, Entry first, Entry payback) {
  final fills = _fills(entries, first, payback);
  final left = _officeOwesOn(entries, payback) - payback.amount;
  final changes = [for (final (cost, part) in fills) EntryChange(cost.id, paidBack: part)];
  return Question(
    id: paybackQuestion(payback),
    title: 'Is the office paying back?',
    short: 'Office paying back?',
    icon: AppIcon.work,
    tone: Tone.moved,
    amount: showChange(payback.amount),
    when: payback.day.shortName,
    facts: [(AppIcon.calendar, payback.day.shortName), (AppIcon.wallet, payback.account)],
    account: payback.account,
    isLikely: fills.every((fill) => fill.$2 == fill.$1.owed),
    waiting: payback.amount,
    holds: [payback],
    why: 'The office owes you ${showTaka(left + payback.amount)}',
    related: [
      for (final (cost, _) in fills)
        Seen(AppIcon.work, cost.shownName, 'Work, ${cost.day.shortName}', showTaka(cost.owed), Tone.moved, cost.id),
    ],
    answers: [
      Answer(
        'Yes, paid back',
        icon: AppIcon.back,
        tone: Tone.moved,
        effect: Effect.none,
        done: left == 0 ? 'All paid back' : '${showTaka(left)} still owed',
        adds: [payback.copyWith(loan: Loan.work)],
        change: changes.first,
        moreChanges: changes.skip(1).toList(),
      ),
      Answer(
        'No, new money',
        icon: AppIcon.close,
        tone: Tone.income,
        effect: Effect.moreIncome,
        done: 'Counted as money in',
        adds: [payback],
      ),
    ],
  );
}
