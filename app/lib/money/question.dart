import '../look/icons.dart';
import '../look/tone.dart';
import 'account.dart';
import 'card_limit.dart';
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
    String? short,
    this.icon = AppIcon.help,
    this.tone = Tone.nothing,
    this.amount = '',
    this.when = '',
    this.facts = const [],
    this.detail = '',
    this.why = '',
    this.relatedName = 'Related',
    this.related = const [],
    this.seen = const [],
    this.seenName = 'What happened',
    this.parts = const [],
    this.partsOf = 0,
    required this.answers,
    this.isLikely = false,
    this.waiting = 0,
    this.account,
    this.accountNote,
    this.isOnlyForHalal = false,
    this.holds = const [],
    this.given,
  }) : short = short ?? title;

  final String id;

  /// The whole question, for its own page.
  final String title;

  /// A few words for the list.
  final String short;
  final AppIcon icon;

  /// The colour of [icon] and [amount].
  final Tone tone;

  /// With its sign, such as "−৳640". Empty when the amount is the question.
  final String amount;

  /// Such as "22 Dec".
  final String when;

  /// The time, the place and the like, each with an icon that says what it is.
  final List<(AppIcon, String)> facts;

  /// One line more, where a page asks for an amount.
  final String detail;

  /// Entries that may belong to this one, and [why] they were picked, such as "Same amount".
  final String why;

  /// The heading above [related], such as "You paid".
  final String relatedName;
  final List<Seen> related;

  /// What happened, oldest first. It is behind a tap, whose name is [seenName].
  final List<Seen> seen;
  final String seenName;

  /// What each person paid of a bill of [partsOf]. The person can leave some out.
  final List<Entry> parts;
  final int partsOf;

  /// With two, a swipe to the right gives the first and a swipe to the left the second.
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
  Question calling(String old, String name) => _copy(
    answers: [for (final answer in answers) answer.calling(old, name)],
    title: title.replaceAll(old, name),
    short: short.replaceAll(old, name),
    detail: detail.replaceAll(old, name),
    account: account == old ? name : account,
    holds: [for (final entry in holds) entry.calling(old, name)],
    parts: [for (final entry in parts) entry.calling(old, name)],
    given: given,
  );

  /// The account it asks about, when Sumbeam just found one. The first answer adds it, the last says it isn't theirs.
  Account? get foundAccount => answers.first.account;

  /// Its answer of the same kind as [answer], such as "Food" for both. Null when it has none, or when that answer can
  /// only be given to one question: one with its own amount or list, or one that settles a bill.
  Answer? sameAs(Answer answer) => answers
      .where(
        (own) =>
            own.name == answer.name &&
            own.group == answer.group &&
            own.needs == answer.needs &&
            own.settles == null &&
            !{Needs.amount, Needs.option}.contains(own.needs),
      )
      .firstOrNull;

  /// The shop it is about, or else the account. Questions with the same one may get the same answer.
  String? get from => holds.firstOrNull?.shownName ?? account;

  Question answered(GivenAnswer? given) => _copy(given: given);
  Question withAnswers(List<Answer> answers) => _copy(answers: answers, given: given);

  Question _copy({
    List<Answer>? answers,
    String? title,
    String? short,
    String? detail,
    String? account,
    List<Entry>? holds,
    List<Entry>? parts,
    required GivenAnswer? given,
  }) => Question(
    id: id,
    title: title ?? this.title,
    short: short ?? this.short,
    icon: icon,
    tone: tone,
    amount: amount,
    when: when,
    facts: facts,
    detail: detail ?? this.detail,
    why: why,
    relatedName: relatedName,
    related: related,
    seen: seen,
    seenName: seenName,
    parts: parts ?? this.parts,
    partsOf: partsOf,
    answers: answers ?? this.answers,
    isLikely: isLikely,
    waiting: waiting,
    account: account ?? this.account,
    accountNote: accountNote,
    isOnlyForHalal: isOnlyForHalal,
    holds: holds ?? this.holds,
    given: given,
  );
}

/// The answers that every one of [questions] has, in the order of the first.
List<Answer> sharedAnswers(List<Question> questions) => [
  if (questions.isNotEmpty)
    for (final answer in questions.first.answers)
      if (questions.every((question) => question.sameAs(answer) != null)) answer,
];

/// One thing that happened, such as a payment an email told about.
class Seen {
  const Seen(this.icon, this.name, this.detail, [this.amount = '', this.tone = Tone.nothing, this.entryId])
    : isGap = false;

  /// Money that moved without any message. This is what the question is about.
  const Seen.gap(this.detail, this.amount)
    : icon = AppIcon.help,
      name = 'No message',
      tone = Tone.nothing,
      entryId = null,
      isGap = true;

  final AppIcon icon;
  final String name;

  /// Mostly when it was.
  final String detail;
  final String amount;
  final Tone tone;

  /// Its entry, if that is in the lists. A tap opens it.
  final String? entryId;
  final bool isGap;
}

/// What an answer still needs before it can be saved.
enum Needs {
  nothing,
  category,

  /// What kind of money came in.
  incomeKind,
  amount,

  /// One of the answer's own [Answer.options].
  option,

  /// The day of the month a card's bill is due. [Answer.billOf] names the card.
  dueDay,

  /// What [Answer.account], a card, owes, typed on "Correct it". Then its limit, on "Card limit" (CC24).
  owed,
  limit,

  /// The split page of [Answer.change]'s entry opens, to change its parts (T13).
  parts,
}

/// What an answer does to the totals.
enum Effect {
  moreSpending('More spending', AppIcon.rises),
  lessSpending('Less spending', AppIcon.falls),
  moreIncome('More income', AppIcon.rises),
  none('No change', AppIcon.same);

  const Effect(this.name, this.icon);

  final String name;
  final AppIcon icon;
}

/// An answer, and what it does to the entries. It is plain data, so the server can send it.
class Answer {
  const Answer(
    this.name, {
    this.icon = AppIcon.check,
    this.tone = Tone.nothing,
    this.effect,
    this.result = '',
    this.group = '',
    this.detail = '',
    this.amount = '',
    this.asks = '',
    this.options = const [],
    this.done = '',
    this.adds = const [],
    this.change,
    this.moreChanges = const [],
    this.needs = Needs.nothing,
    this.settles,
    this.isIslamic,
    this.account,
    this.billOf,
    this.dueOn,
    this.billAmount,
    this.countedIn,
    this.sameAs,
    this.opens,
    this.limitOf,
    this.limitKind,
    this.isMissing = false,
    this.stopsAsking = false,
    this.joinsShops = false,
  });

  final String name;
  final AppIcon icon;
  final Tone tone;

  /// Null where the group or the question says it already.
  final Effect? effect;

  /// What this answer does, in words, such as "Purchase becomes ৳0". It replaces [effect]'s name.
  final String result;

  /// Answers with the same one stand together under it, such as "Moved".
  final String group;

  /// For an answer that is one of another's [options]: when it was, and how much.
  final String detail;
  final String amount;

  /// What the sheet with the [options] is called, such as "Which one came back?".
  final String asks;
  final List<Answer> options;

  /// What the question says once this is chosen.
  final String done;
  final List<Entry> adds;
  final EntryChange? change;

  /// Other entries this answer changes too, such as several work costs that one payment from the office pays back.
  final List<EntryChange> moreChanges;
  final Needs needs;

  /// The bill or the expected money this answer says is here, by name.
  final String? settles;

  /// What the answer says about the account of the entry it adds, so Sumbeam asks only once.
  final bool? isIslamic;

  /// An account the answer says is the person's.
  final Account? account;

  /// The card whose bill this answer gives a due day to.
  final String? billOf;

  /// The due day the person picked for [billOf]'s bill.
  final DateTime? dueOn;

  /// The total the person picked for [billOf]'s bill, from its statement.
  final int? billAmount;

  /// The account whose amount already holds what [adds] moves. The other account gains or loses it.
  final String? countedIn;

  /// The person's account that [account] is part of. It was there twice.
  final String? sameAs;

  /// The closed card this answer opens again.
  final String? opens;

  /// The card whose limit this answer says works as [limitKind] (CC19).
  final String? limitOf;
  final LimitKind? limitKind;

  /// [adds] was in no amount yet, so every account it touches moves (CC24).
  final bool isMissing;

  /// The question isn't asked again until it changes. Its id is kept in the settings.
  final bool stopsAsking;

  /// The answer changes which shop names join, so the messages are matched again (C31).
  final bool joinsShops;

  /// The entry a label can go on. Null when this answer leaves none.
  String? get entryId => adds.firstOrNull?.id ?? change?.entryId;

  Answer _copy({
    String? done,
    List<Entry>? adds,
    EntryChange? change,
    List<Answer>? options,
    Needs needs = Needs.nothing,
    String? opens,
    String? limitOf,
  }) => Answer(
    name,
    icon: icon,
    tone: tone,
    effect: effect,
    result: result,
    group: group,
    detail: detail,
    amount: amount,
    asks: asks,
    options: options ?? this.options,
    done: done ?? this.done,
    adds: adds ?? this.adds,
    change: change ?? this.change,
    moreChanges: moreChanges,
    needs: needs,
    settles: settles,
    isIslamic: isIslamic,
    account: account,
    billOf: billOf,
    dueOn: dueOn,
    billAmount: billAmount,
    sameAs: sameAs,
    countedIn: countedIn,
    opens: opens ?? this.opens,
    limitOf: limitOf ?? this.limitOf,
    limitKind: limitKind,
    isMissing: isMissing,
    stopsAsking: stopsAsking,
    joinsShops: joinsShops,
  );

  Answer calling(String old, String name) => _copy(
    adds: [for (final entry in adds) entry.calling(old, name)],
    change: change?.calling(old, name),
    options: [for (final option in options) option.calling(old, name)],
    needs: needs,
    opens: opens == old ? name : null,
    limitOf: limitOf == old ? name : null,
  );

  Answer withDueOn(DateTime day) => Answer(name, icon: icon, tone: tone, done: done, billOf: billOf, dueOn: day);

  Answer withCategory(String category) => _copy(
    done: change?.isForShop ?? false ? '$category, from now on' : '$category$_sum',
    adds: [for (final entry in adds) entry.kind == EntryKind.spent ? entry.copyWith(category: category) : entry],
    change: change?.withCategory(category),
  );

  /// Such as "Salary". An entry of money in is called what it is.
  Answer withKind(String kind) => _copy(
    done: '$kind$_sum',
    adds: [
      for (final entry in adds)
        entry.kind == EntryKind.income
            ? entry.copyWith(name: kind, interest: kind == 'Interest' ? Interest.added : null)
            : entry,
    ],
  );

  Answer withAmount(int amount) => _copy(
    done: '${showTaka(amount)} added',
    adds: [for (final entry in adds) entry.copyWith(amount: amount)],
  );

  /// Without what [others] paid, which is money in after all.
  Answer without(List<Entry> others) {
    final change = this.change;
    if (others.isEmpty || change == null) return this;
    final sum = others.fold(0, (sum, entry) => sum + entry.amount);
    return _copy(
      done: change.paidBack == sum ? 'Nothing taken off' : 'Took off ${showTaka(change.paidBack - sum)}',
      adds: [...adds, ...others],
      change: EntryChange(change.entryId, paidBack: change.paidBack - sum),
      needs: needs,
    );
  }

  /// ", −৳640", or nothing when it is about more than one entry.
  String get _sum {
    if (adds.length != 1 || adds.single.kind == EntryKind.moved) return '';
    final amount = adds.single.amount;
    return ', ${showChange(adds.single.kind == EntryKind.income ? amount : -amount)}';
  }
}

/// A change to an entry that is already there: its category, what a friend paid back, or that it only moved.
class EntryChange {
  const EntryChange(
    this.entryId, {
    this.category,
    this.isForShop = false,
    this.paidBack = 0,
    this.name,
    this.movedFrom,
    this.movedTo,
    this.unsplit = false,
  });

  final String entryId;
  final String? category;

  /// The category is for every entry from the same shop, later ones too.
  final bool isForShop;
  final int paidBack;

  /// When it was a move between the person's own accounts: its new name, and the account on each side.
  final String? name;
  final String? movedFrom;
  final String? movedTo;

  /// The entry's parts go, and all of it is its own category again (T13).
  final bool unsplit;

  EntryChange withCategory(String category) => EntryChange(entryId, category: category, isForShop: isForShop);

  EntryChange calling(String old, String name) => EntryChange(
    entryId,
    category: category,
    isForShop: isForShop,
    paidBack: paidBack,
    name: this.name?.replaceAll(old, name),
    movedFrom: movedFrom == old ? name : movedFrom,
    movedTo: movedTo == old ? name : movedTo,
  );

  Entry appliedTo(Entry entry) => unsplit
      ? entry.copyWith(parts: const [])
      : category == null && paidBack == 0 && movedTo == null
      ? entry
      : movedTo == null
      ? entry.copyWith(category: category, paidBack: (entry.paidBack + paidBack).clamp(0, entry.wholeAmount))
      : entry.copyWith(
          kind: EntryKind.moved,
          category: 'Transfer',
          name: name,
          account: movedFrom,
          toAccount: movedTo,
          paidBack: 0,
        );
}

/// The answer the person gave, with what is needed to take it back.
class GivenAnswer {
  const GivenAnswer(
    this.answer, {
    this.before = const [],
    this.wasIslamic,
    this.bills,
    this.expected,
    this.investments,
    this.bill,
    this.into,
    this.closedOn,
    this.limit,
  });

  final Answer answer;

  /// The card's limit as it was, when the answer said how it works.
  final CardLimit? limit;

  /// The day the card was closed, when the answer opened it again.
  final DateTime? closedOn;

  /// The account as it was, when the answer merged [Answer.account] into it.
  final Account? into;

  /// The card's bill as it was, when the answer gave it a due day.
  final CardBill? bill;

  /// The changed entries as they were. One answer about a shop changes all that aren't sorted yet.
  final List<Entry> before;

  /// The account as it was, when the answer said whether it is Islamic.
  final bool? wasIslamic;

  /// What was still to come as it was, when the answer settled something.
  final List<MonthlyBill>? bills;
  final List<Expected>? expected;
  final List<Investment>? investments;
}
