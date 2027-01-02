import 'package:sumbeam_reader/sumbeam_reader.dart' show LineKind, StatementLine;

import '../look/icons.dart';
import '../look/tone.dart';
import '../money/account.dart';
import '../money/days.dart';
import '../money/entry.dart';
import '../money/question.dart';
import '../money/taka.dart';
import 'rows.dart';

/// The Inbox questions about a card statement's lines (CC18), as `local/check_statements.dart` finds them.
class StatementQuestions {
  StatementQuestions(this._accounts, this._names, this._byKey);

  final List<Account> _accounts;

  /// Names by id.
  final Map<String, String> _names;

  /// Entries by the key the questions use.
  final Map<String, Entry> _byKey;

  Question? build(String id, String type, Row detail) {
    final card = _names[detail['card']];
    if (card == null) return null;
    final entry = _byKey[detail['entry']];
    return switch (type) {
      'statement_line' => _line(id, card, StatementLine.fromJson(detail['line']! as Row)),
      'statement_amount' when entry != null => _amount(id, card, StatementLine.fromJson(detail['line']! as Row), entry),
      'statement_entry' when entry != null => _entry(id, card, entry),
      'bill_differs' => _bill(id, card, detail.amount('amount_minor')!, detail.amount('typed_minor')!),
      _ => null,
    };
  }

  static const _onlyThere = 'only on the statement';

  /// A line the card's entries don't have.
  Question _line(String id, String card, StatementLine line) {
    final minor = line.amount.minor;
    final name = showName(line.words);
    final (title, kind, category, tone, effect) = switch (line.kind) {
      LineKind.purchase => ('Add this payment?', EntryKind.spent, 'Not sorted', Tone.spending, Effect.moreSpending),
      // A fee keeps the bank's own name for it, such as "Late Payment Fee" (CC7).
      LineKind.fee => ('Add this fee?', EntryKind.spent, 'Bills', Tone.spending, Effect.moreSpending),
      LineKind.refund => ('Add this refund?', EntryKind.income, 'Refund', Tone.income, Effect.lessSpending),
      LineKind.cardPayment => ('Add this card payment?', EntryKind.moved, 'Transfer', Tone.moved, Effect.none),
    };
    Entry added({String? from}) => Entry(
      id: 'answer-$id',
      kind: kind,
      day: line.on,
      name: line.kind == LineKind.cardPayment ? '$card bill' : name,
      category: category,
      amount: minor,
      account: from ?? card,
      toAccount: from == null ? null : card,
      source: EntrySource.noMessage,
    );
    final add = switch (line.kind) {
      LineKind.cardPayment => _payment(id, card, line, added),
      LineKind.refund => _refund(card, line, added()),
      _ => null,
    };
    return Question(
      id: id,
      title: title,
      short: name,
      icon: AppIcon.bill,
      tone: tone,
      amount: switch (kind) {
        EntryKind.spent => showChange(-minor),
        EntryKind.income => showChange(minor),
        EntryKind.moved => showTaka(minor),
      },
      when: line.on.shortName,
      facts: [(AppIcon.calendar, line.on.shortName), (AppIcon.bill, '$name · $_onlyThere')],
      account: card,
      waiting: null,
      answers: [
        add ?? Answer('Add it', icon: AppIcon.plus, tone: tone, effect: effect, done: 'Added', adds: [added()]),
        _already(card, line),
      ],
    );
  }

  /// The card's entries near that day, to pick the one the line is, so it never comes back.
  Answer _already(String card, StatementLine line) {
    final near = [
      for (final e in _byKey.values)
        if ((e.account == card || e.toAccount == card) && e.day.difference(line.on).inDays.abs() <= 7) e,
    ]..sort((a, b) => a.day.difference(line.on).inDays.abs().compareTo(b.day.difference(line.on).inDays.abs()));
    const plain = Answer('Already added', icon: AppIcon.check, effect: Effect.none, done: 'Kept as it is');
    if (near.isEmpty) return plain;
    return Answer(
      plain.name,
      icon: plain.icon,
      effect: Effect.none,
      needs: Needs.option,
      asks: 'Which one is it?',
      done: plain.done,
      options: [
        for (final e in near.take(5))
          Answer(
            e.shownName,
            icon: AppIcon.check,
            detail: e.day.shortName,
            amount: showTaka(e.amount),
            effect: Effect.none,
            done: 'Same as ${e.shownName}',
          ),
      ],
    );
  }

  /// A refund: which of the card's purchases came back, as "Card went up" asks (`ask_about_gap.dart`).
  Answer? _refund(String card, StatementLine line, Entry added) {
    final minor = line.amount.minor;
    final purchases =
        [
          for (final e in _byKey.values)
            if (e.kind == EntryKind.spent && e.account == card && !e.day.isAfter(line.on)) e,
        ]..sort(
          (a, b) => (a.amount == minor) == (b.amount == minor) ? b.day.compareTo(a.day) : (a.amount == minor ? -1 : 1),
        );
    if (purchases.isEmpty) return null;
    return Answer(
      'Add it',
      icon: AppIcon.plus,
      tone: Tone.income,
      effect: Effect.lessSpending,
      asks: 'Which one came back?',
      needs: Needs.option,
      options: [
        for (final purchase in purchases.take(5))
          Answer(
            purchase.shownName,
            icon: AppIcon.back,
            detail: purchase.day.shortName,
            amount: showTaka(purchase.amount),
            done: '${purchase.shownName}, now ${showTaka(purchase.amount - minor)}',
            change: EntryChange(purchase.id, paidBack: minor),
          ),
        Answer('Not here', icon: AppIcon.other, done: 'Added as a refund', adds: [added]),
      ],
    );
  }

  /// A card payment: the move out of a bank account that matches it, or else the account it came from.
  Answer _payment(String id, String card, StatementLine line, Entry Function({String? from}) added) {
    final out = [
      for (final e in _byKey.values)
        if (e.kind != EntryKind.income &&
            e.toAccount == null &&
            e.account != card &&
            e.amount == line.amount.minor &&
            e.day.difference(line.on).inDays.abs() <= 3)
          e,
    ].firstOrNull;
    if (out != null) {
      return Answer(
        'Add it',
        icon: AppIcon.plus,
        tone: Tone.moved,
        effect: Effect.none,
        done: 'Moved from ${out.account}, not spent',
        change: EntryChange(out.id, name: '$card bill', movedFrom: out.account, movedTo: card),
      );
    }
    return Answer(
      'Add it',
      icon: AppIcon.plus,
      tone: Tone.moved,
      effect: Effect.none,
      needs: Needs.option,
      asks: 'Paid from which account?',
      done: 'Moved, not spent',
      options: [
        for (final a in _accounts)
          if (!a.isCard && a.name != card)
            Answer(
              a.name,
              icon: AppIcon.bank,
              effect: Effect.none,
              done: 'Moved from ${a.name}',
              adds: [added(from: a.name)],
            ),
      ],
    );
  }

  /// An entry the statement has with another amount.
  Question _amount(String id, String card, StatementLine line, Entry entry) => Question(
    id: id,
    title: 'Which amount is right?',
    short: entry.shownName,
    icon: AppIcon.same,
    tone: Tone.spending,
    when: entry.day.shortName,
    facts: [(AppIcon.calendar, entry.day.shortName), (AppIcon.bill, '${entry.shownName} · the two differ')],
    account: card,
    waiting: entry.amount,
    holds: [entry],
    answers: [
      Answer(
        'Statement ${showTaka(line.amount.minor)}',
        icon: AppIcon.bill,
        effect: line.amount.minor > entry.amount ? Effect.moreSpending : Effect.lessSpending,
        done: 'Changed to ${showTaka(line.amount.minor)}',
        adds: [entry.copyWith(amount: line.amount.minor)],
      ),
      Answer('Mine ${showTaka(entry.amount)}', icon: AppIcon.check, effect: Effect.none, done: 'Kept', adds: [entry]),
    ],
  );

  /// An entry on the card that the statement doesn't have.
  Question _entry(String id, String card, Entry entry) {
    final isOut = entry.kind == EntryKind.spent;
    return Question(
      id: id,
      title: 'Is this on your card?',
      short: entry.shownName,
      icon: AppIcon.bill,
      tone: isOut ? Tone.spending : Tone.nothing,
      amount: isOut ? showChange(-entry.amount) : showTaka(entry.amount),
      when: entry.day.shortName,
      facts: [(AppIcon.calendar, entry.day.shortName), (AppIcon.bill, '${entry.shownName} · not on the statement')],
      account: card,
      waiting: entry.amount,
      holds: [entry],
      answers: [
        Answer(
          'Keep it',
          icon: AppIcon.check,
          effect: isOut ? Effect.moreSpending : Effect.none,
          done: 'Kept',
          adds: [entry],
        ),
        Answer(
          'Other card',
          icon: AppIcon.card,
          effect: isOut ? Effect.moreSpending : Effect.none,
          needs: Needs.option,
          asks: 'Which card?',
          done: 'Moved to another card',
          options: [
            for (final a in _accounts)
              if (a.isCard && a.name != card)
                Answer(
                  a.name,
                  icon: AppIcon.card,
                  done: 'On ${a.name}',
                  adds: [entry.copyWith(account: a.name)],
                ),
          ],
        ),
        const Answer('Remove', icon: AppIcon.trash, tone: Tone.spending, effect: Effect.none, done: 'Removed'),
      ],
    );
  }

  /// The person typed this bill, and the statement says another total. Theirs stays until they choose.
  Question _bill(String id, String card, int statement, int typed) => Question(
    id: id,
    title: 'Which bill amount is right?',
    short: 'Bill amount?',
    icon: AppIcon.same,
    tone: Tone.spending,
    facts: const [(AppIcon.bill, 'You typed a different one')],
    account: card,
    waiting: null,
    answers: [
      Answer(
        'Statement ${showTaka(statement)}',
        icon: AppIcon.bill,
        done: 'Bill is ${showTaka(statement)}',
        billOf: card,
        billAmount: statement,
      ),
      Answer('Mine ${showTaka(typed)}', icon: AppIcon.check, effect: Effect.none, done: 'Kept'),
    ],
  );
}
