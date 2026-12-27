import '../look/tone.dart';
import '../money/entry.dart';
import '../money/my_money.dart';
import '../money/question.dart';
import '../money/taka.dart';
import '../settings/settings.dart';

/// What a card in the Inbox is about, so that a filter can find it.
class About {
  const About({this.accounts = const {}, this.kind, this.amount, this.day});

  /// Before an answer nobody knows for sure, so this is what Sumbeam saw. A move that has to be confirmed counts as one.
  factory About.question(MyMoney money, Question question) {
    final likeliest = question.answers.first;
    final changed = {for (final answer in question.answers) ?answer.change?.entryId};
    final seen = question.holds.isNotEmpty
        ? question.holds
        : likeliest.adds.isNotEmpty
        ? likeliest.adds
        : [...money.entries.where((entry) => changed.contains(entry.id))];
    return About(
      accounts: {
        ?question.account,
        // What an answer would change may be on another account, such as the dinner a friend paid back.
        for (final entry in seen)
          if (question.account == null || !changed.contains(entry.id)) ...[entry.account, ?entry.toAccount],
      },
      kind: switch (question.tone) {
        Tone.spending => EntryKind.spent,
        Tone.income => EntryKind.income,
        Tone.moved => EntryKind.moved,
        Tone.nothing => seen.firstOrNull?.kind,
      },
      amount: question.waiting ?? seen.firstOrNull?.amount,
      day: seen.firstOrNull?.day,
    );
  }

  final Set<String> accounts;
  final EntryKind? kind;

  /// In poisha.
  final int? amount;
  final DateTime? day;

  static final _large = taka(5000);

  bool fits(ChosenFilter chosen, DateTime today) => switch (chosen.filter) {
    null => true,
    InboxFilter.account => accounts.contains(chosen.account),
    InboxFilter.moneyOut => kind == EntryKind.spent,
    InboxFilter.moneyIn => kind == EntryKind.income,
    InboxFilter.transfers => kind == EntryKind.moved,
    InboxFilter.large => (amount ?? 0) > _large,
    InboxFilter.lastWeek => day != null && today.difference(day!).inDays < 7,
  };
}

/// The one filter that is on. Without a [filter], everything shows.
class ChosenFilter {
  const ChosenFilter([this.filter, this.account]);

  static const all = ChosenFilter();

  final InboxFilter? filter;

  /// Which account, when that is the filter.
  final String? account;
}
