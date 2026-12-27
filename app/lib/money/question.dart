import '../look/icons.dart';
import 'account.dart';
import 'entry.dart';
import 'expected.dart';
import 'investment.dart';
import 'monthly_bill.dart';
import 'taka.dart';

/// Something Sumbeam couldn't be sure about. It asks here instead of guessing.
class Question {
  const Question({
    required this.id,
    required this.title,
    required this.detail,
    required this.seen,
    required this.answers,
    this.isLikely = false,
    this.waiting = 0,
    this.account,
    this.accountNote,
    this.isOnlyForHalal = false,
    this.holds = const [],
    this.given,
  });

  final String id;
  final String title;
  final String detail;

  /// The messages and amounts behind the question.
  final List<Seen> seen;

  /// Two or three. With two, a swipe to the right gives the first and a swipe to the left the second.
  final List<Answer> answers;

  /// The evidence for the first answer is strong, so its button stands out.
  final bool isLikely;

  /// The money in it that is in no total yet. Null when the amount itself is the question.
  final int? waiting;

  /// The account it is about, and what that account's row says until this is answered.
  final String? account;
  final String? accountNote;

  /// With Regular, interest and halal profit are both income, so there is nothing to ask.
  final bool isOnlyForHalal;

  /// Entries that are in no list until this is answered. An answer adds those that are real.
  final List<Entry> holds;

  /// Null until the person answers.
  final GivenAnswer? given;

  bool get isAnswered => given != null;

  /// The same question after an account got another name.
  Question calling(String old, String name) => Question(
    id: id,
    title: title.replaceAll(old, name),
    detail: detail.replaceAll(old, name),
    seen: seen,
    answers: [for (final answer in answers) answer.calling(old, name)],
    isLikely: isLikely,
    waiting: waiting,
    account: account == old ? name : account,
    accountNote: accountNote,
    isOnlyForHalal: isOnlyForHalal,
    holds: [for (final entry in holds) entry.calling(old, name)],
    given: given,
  );

  /// The account it asks about, when Sumbeam just found one. The first answer adds it, the last says it isn't theirs.
  Account? get foundAccount => answers.first.account;

  Question answered(GivenAnswer? given) => _copy(answers, given);
  Question withAnswers(List<Answer> answers) => _copy(answers, given);

  Question _copy(List<Answer> answers, GivenAnswer? given) => Question(
    id: id,
    title: title,
    detail: detail,
    seen: seen,
    answers: answers,
    isLikely: isLikely,
    waiting: waiting,
    account: account,
    accountNote: accountNote,
    isOnlyForHalal: isOnlyForHalal,
    holds: holds,
    given: given,
  );
}

/// One thing Sumbeam saw, such as an email.
class Seen {
  const Seen(this.icon, this.name, this.detail, [this.amount = '']);

  final AppIcon icon;
  final String name;
  final String detail;
  final String amount;
}

/// What an answer still needs before it can be saved.
enum Needs { nothing, category, amount }

/// An answer, and what it does to the entries. It is plain data, so the server can send it.
class Answer {
  const Answer(
    this.name, {
    this.done = '',
    this.adds = const [],
    this.change,
    this.needs = Needs.nothing,
    this.settles,
    this.isIslamic,
    this.account,
  });

  final String name;

  /// What the question says once this is chosen.
  final String done;
  final List<Entry> adds;
  final EntryChange? change;
  final Needs needs;

  /// The bill or the expected money this answer says is here, by name.
  final String? settles;

  /// What the answer says about the account of the entry it adds, so Sumbeam asks only once.
  final bool? isIslamic;

  /// An account the answer says is the person's.
  final Account? account;

  Answer calling(String old, String name) => Answer(
    this.name,
    done: done,
    adds: [for (final entry in adds) entry.calling(old, name)],
    change: change,
    needs: needs,
    settles: settles,
    isIslamic: isIslamic,
    account: account,
  );

  Answer withCategory(String category) => Answer(
    name,
    done: change == null ? 'Counted as $category' : '$category, from now on',
    adds: [for (final entry in adds) entry.kind == EntryKind.spent ? entry.copyWith(category: category) : entry],
    change: change == null ? null : EntryChange(change!.entryId, category: category),
    settles: settles,
  );

  Answer withAmount(int amount) => Answer(
    name,
    done: '${showTaka(amount)} added',
    adds: [for (final entry in adds) entry.copyWith(amount: amount)],
    settles: settles,
  );
}

/// A change to an entry that is already there: its category, or what a friend paid back.
class EntryChange {
  const EntryChange(this.entryId, {this.category, this.paidBack = 0});

  final String entryId;
  final String? category;
  final int paidBack;
}

/// The answer the person gave, with what is needed to take it back.
class GivenAnswer {
  const GivenAnswer(this.answer, {this.before, this.wasIslamic, this.bills, this.expected, this.investments});

  final Answer answer;

  /// The changed entry as it was.
  final Entry? before;

  /// The account as it was, when the answer said whether it is Islamic.
  final bool? wasIslamic;

  /// What was still to come as it was, when the answer settled something.
  final List<MonthlyBill>? bills;
  final List<Expected>? expected;
  final List<Investment>? investments;
}
