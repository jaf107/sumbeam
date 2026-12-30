import '../look/icons.dart';
import '../look/tone.dart';
import '../money/account.dart';
import '../money/days.dart';
import '../money/entry.dart';
import '../money/question.dart';
import '../money/taka.dart';
import 'rows.dart';

/// "Stop asking" keeps the question's id, so it asks again only when the gap changes.
String limitGapId(Account card, int gap) => 'limit_gap:${card.mark}:$gap';

/// Asks why a card's limit, what it owes and what its bank says is left don't add up (CC24). The app works this out
/// itself, so nothing is saved for it but the answer's entries, and "Stop asking".
Question? limitGapQuestion(
  Account card, {
  required List<Entry> entries,
  required List<Account> accounts,
  required AppIcon Function(Entry entry) iconOf,
}) {
  final owed = card.amount ?? 0;
  final gap = card.isClosed ? null : card.limit.gapWith(owed);
  if (gap == null) return null;
  final id = limitGapId(card, gap);
  final isCharge = gap > 0;
  final title = isCharge ? 'Is a charge missing?' : 'Is a payment missing?';
  final limit = card.limit;
  // The missing money came before the first of the two alerts.
  final day = dhakaDay(limit.steadySince!);
  return Question(
    id: id,
    title: title,
    icon: AppIcon.card,
    amount: showTaka(gap.abs()),
    facts: [
      (AppIcon.card, '${showTaka(limit.takaLeft!)} left of ${showTaka(limit.taka!)}'),
      (AppIcon.bill, 'You owe ${showTaka(owed)}'),
    ],
    account: card.name,
    accountNote: title,
    answers: [
      if (isCharge)
        Answer(
          'Add the charge',
          icon: AppIcon.plus,
          tone: Tone.spending,
          effect: Effect.moreSpending,
          isMissing: true,
          adds: [_entry(id, day, EntryKind.spent, 'Card charge', gap, card.name)],
          needs: Needs.category,
        )
      else ...[
        Answer(
          'Add a payment',
          icon: AppIcon.bill,
          tone: Tone.moved,
          effect: Effect.none,
          asks: 'Which one is it?',
          needs: Needs.option,
          options: _payments(id, card, -gap, entries, accounts, iconOf, day: day),
        ),
        if (_refunds(card, -gap, entries, iconOf) case final refunds when refunds.isNotEmpty)
          Answer(
            'Add a refund',
            icon: AppIcon.back,
            tone: Tone.income,
            effect: Effect.lessSpending,
            asks: 'Which one came back?',
            needs: Needs.option,
            options: refunds,
          ),
      ],
      Answer('Correct what I owe', icon: AppIcon.note, effect: Effect.none, needs: Needs.owed, account: card),
      Answer('Correct the limit', icon: AppIcon.note, effect: Effect.none, needs: Needs.limit, account: card),
      const Answer('Stop asking', icon: AppIcon.close, effect: Effect.none, stopsAsking: true),
    ],
  );
}

Entry _entry(String id, DateTime day, EntryKind kind, String name, int amount, String account, {String? to}) => Entry(
  id: 'answer-$id${to == null ? '' : '-$account'}',
  kind: kind,
  day: day,
  name: name,
  category: kind == EntryKind.spent ? 'Other' : 'Transfer',
  amount: amount,
  account: account,
  toAccount: to,
);

/// Money out of the person's own accounts in the days before the first alert that isn't counted as spending, then a
/// new payment from each account. So nothing is counted twice.
List<Answer> _payments(
  String id,
  Account card,
  int amount,
  List<Entry> entries,
  List<Account> accounts,
  AppIcon Function(Entry entry) iconOf, {
  required DateTime day,
}) {
  final moves = [
    for (final e in entries)
      if (e.kind == EntryKind.moved && e.toAccount == null && e.account != card.name)
        if (!e.day.isAfter(day) && day.difference(e.day).inDays <= 3) e,
  ];
  return [
    for (final e in moves)
      Answer(
        e.shownName,
        icon: iconOf(e),
        detail: '${e.account}, ${e.day.shortName}',
        amount: showTaka(e.amount),
        done: '${card.name} bill',
        change: EntryChange(e.id, name: '${card.name} bill', movedFrom: e.account, movedTo: card.name),
      ),
    for (final from in accounts)
      if (!from.isCard && !from.isClosed)
        Answer(
          'New payment',
          icon: from.kind.icon,
          detail: 'From ${from.name}',
          done: '${card.name} bill',
          isMissing: true,
          adds: [_entry(id, day, EntryKind.moved, '${card.name} bill', amount, from.name, to: card.name)],
        ),
  ];
}

/// The card's purchases a refund of [amount] could be for, the newest first.
// ponytail: a refund for something bought before Sumbeam read the card has no purchase here; "Correct what I owe"
// covers it.
List<Answer> _refunds(Account card, int amount, List<Entry> entries, AppIcon Function(Entry entry) iconOf) {
  final purchases = [
    for (final e in entries)
      if (e.kind == EntryKind.spent && e.account == card.name && e.amount >= amount) e,
  ]..sort((a, b) => b.day.compareTo(a.day));
  return [
    for (final e in purchases.take(5))
      Answer(
        e.shownName,
        icon: iconOf(e),
        detail: e.day.shortName,
        amount: showTaka(e.amount),
        done: '${e.shownName}, now ${showTaka(e.amount - amount)}',
        change: EntryChange(e.id, paidBack: amount),
      ),
  ];
}
