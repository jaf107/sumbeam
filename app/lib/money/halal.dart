import 'changes.dart';
import 'days.dart';
import 'entry.dart';
import 'my_money.dart';

/// What happens to interest when the person chose Halal. With Regular it is income like any other.
///
/// The bank's interest stays in the account's amount, so the total always matches the bank. It is only left out of
/// income, until the person gives the same amount away.
extension Halal on MyMoney {
  bool get isHalal => settings.isHalal;

  bool isIslamic(String account) => accountCalled(account)?.isIslamic ?? false;

  /// Interest that isn't income. On an Islamic account it is halal profit, so that is income.
  bool isKeptApart(Entry entry) => isHalal && entry.interest == Interest.added && !isIslamic(entry.account);

  /// Interest a card charged. It is still spending, because the money is gone.
  bool isInterestPaid(Entry entry) => isHalal && entry.interest == Interest.charged && !isIslamic(entry.account);

  /// The entries that may count as income or spending. Every total starts from these. Loans and their returns never do.
  List<Entry> get counted => [...entries.where((e) => e.loan == null && !isKeptApart(e))];

  /// Newest first.
  List<Entry> get keptApart => latestFirst(entries.where(isKeptApart));
  List<Entry> get givenAway => latestFirst(entries.where((e) => e.interest == Interest.givenAway));

  /// Zero with Regular, and never below zero when more was given than came in.
  int get leftToGive {
    if (!isHalal) return 0;
    final left = _sum(keptApart) - _sum(givenAway);
    return left < 0 ? 0 : left;
  }

  /// This account's amount still includes interest to give away.
  bool includesInterest(String account) => leftToGive > 0 && keptApart.any((e) => e.account == account);

  /// What a card charged this month.
  List<Entry> interestPaidOn(String card) => latestFirst(
    entries.where((e) => e.account == card && isInterestPaid(e) && e.day.firstOfMonth == today.firstOfMonth),
  );

  /// What a list says about an entry that has to do with interest or a loan. Null for every other entry.
  String? kindNote(Entry entry) => entry.loanNote ?? _kindNote(entry);

  String? _kindNote(Entry entry) => entry.interest == Interest.givenAway
      ? 'Given away, not spending'
      : isKeptApart(entry)
      ? 'Interest to give away'
      : isInterestPaid(entry)
      ? 'Interest you paid'
      : null;

  /// Everything that is left goes, from one account.
  MyMoney withInterestGiven({required String from}) => withEntry(
    Entry(
      id: newId,
      kind: EntryKind.moved,
      day: today,
      name: 'Interest given away',
      category: 'Transfer',
      amount: leftToGive,
      account: from,
      interest: Interest.givenAway,
    ),
  );

  /// The person says whether an account or card is Islamic. What the bank added there is then called halal profit.
  MyMoney withIslamic(String account, bool isIslamic) => copyWith(
    accounts: [for (final a in accounts) a.name == account ? a.copyWith(isIslamic: isIslamic) : a],
    entries: [
      for (final e in entries)
        e.account == account && e.interest == Interest.added ? e.copyWith(name: _nameFor(e.name, isIslamic)) : e,
    ],
  );
}

/// A name the person or the bank gave stays as it is.
String _nameFor(String name, bool isIslamic) => switch (name) {
  'Bank interest' || 'Interest' when isIslamic => 'Halal profit',
  'Halal profit' when !isIslamic => 'Bank interest',
  _ => name,
};

int _sum(List<Entry> entries) => entries.fold(0, (sum, e) => sum + e.amount);
