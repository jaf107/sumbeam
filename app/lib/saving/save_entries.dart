import 'package:flutter/foundation.dart' show listEquals;

import '../money/account.dart';
import '../money/entry.dart';
import '../money/loans.dart';
import '../money/make_id.dart';
import '../money/my_money.dart';
import '../money/question.dart';
import '../money/split.dart';
import 'change.dart';
import 'saved.dart';

/// Finds what changed in the entries and in the answers of the Inbox.
class SaveEntries {
  SaveEntries(this._before, this._after, this._saved, this._now);

  final MyMoney _before;
  final MyMoney _after;
  final Saved _saved;
  final String _now;

  /// Entries that didn't exist before. Only these change an account's amount on the server by themselves.
  final added = <Entry>[];

  /// Which entries put money into an investment or brought it back. These come after the investments themselves.
  List<Change> get investmentLinks {
    final (old, now) = (_linked(_before), _linked(_after));
    return [
      for (final MapEntry(key: id, value: row) in old.entries)
        if (!now.containsKey(id)) Change.delete('investment_moves', {'entry_id': row['entry_id']}),
      for (final MapEntry(key: id, value: row) in now.entries)
        if (!old.containsKey(id)) Change.add('investment_moves', {'id': makeId(), ...row}),
    ];
  }

  Map<String, Map<String, Object?>> _linked(MyMoney money) {
    final investments = {for (final one in money.investments) one.name};
    return {
      for (final entry in money.entries)
        if (entry.kind == EntryKind.moved)
          if ([entry.account, entry.toAccount].where(investments.contains).firstOrNull case final name?)
            entry.id: {
              'investment_id': _saved.investment(name),
              'entry_id': _saved.entry(entry.id),
              'type': name == entry.toAccount ? 'put_in' : 'came_back',
              'amount_minor': entry.wholeAmount,
              'moved_on': dateText(entry.day),
            },
    };
  }

  List<Change> get all => [..._questions, ..._entries];

  late final _questions = [
    for (final question in _after.questions)
      if (_before.questions.where((q) => q.id == question.id).firstOrNull case final old?)
        if (!identical(old.given, question.given)) ..._answer(question),
  ];

  /// Money the person said returns no loan. 'other' remembers that, so the Inbox doesn't ask again.
  late final _newMoney = {
    for (final question in _after.questions)
      if (isPaybackQuestion(question.id) && question.given != null && question.given!.answer.change == null)
        for (final entry in question.holds) entry.id,
  };

  late final _wereHeld = {
    for (final question in _after.questions)
      for (final entry in question.holds) entry.id,
  };

  List<Change> _answer(Question question) {
    final answer = question.given?.answer;
    final shown = {for (final entry in _after.entries) entry.id};
    return [
      // Unknown shops and a card's limit gap are the app's own questions. What the answer changed is saved instead.
      if (!question.id.startsWith('shop:') &&
          !question.id.startsWith('limit_gap:') &&
          !isPaybackQuestion(question.id) &&
          !isPartsQuestion(question.id))
        Change.put('questions', {
          'id': question.id,
          'answer': answer == null ? null : {'chose': answer.name},
          'answered_at': answer == null ? null : _now,
        }),
      for (final held in question.holds)
        if (answer == null)
          ..._correct(held)
        else if (!shown.contains(held.id))
          // A friend's share did arrive, so the account keeps it. Everything else wasn't real.
          Change.put(
            'corrections',
            (answer.change?.paidBack ?? 0) > 0
                ? {
                    'entry_id': held.id,
                    'changed': ['label'],
                    'label': 'share_paid_back',
                  }
                : {'entry_id': held.id, 'deleted_at': _now},
          ),
    ];
  }

  late final _entries = () {
    final old = {for (final entry in _before.entries) entry.id: entry};
    final now = {for (final entry in _after.entries) entry.id: entry};
    final held = {
      for (final question in _after.questions)
        if (!question.isAnswered)
          for (final entry in question.holds) entry.id,
    };
    return [
      for (final entry in _after.entries)
        if (!identical(old[entry.id], entry))
          if (_saved.entries.containsKey(entry.id)) ..._correct(entry) else ..._add(entry),
      for (final entry in _before.entries)
        if (!now.containsKey(entry.id) && !held.contains(entry.id))
          Change.put('corrections', {'entry_id': _saved.entry(entry.id), 'deleted_at': _now}),
    ];
  }();

  List<Change> _add(Entry entry) {
    added.add(entry);
    _saved.entries[entry.id] = entry;
    final id = _saved.entry(entry.id);
    return [
      Change.add('entries', {
        'id': id,
        ..._places(entry),
        'amount_minor': entry.wholeAmount,
        'happened_at': _moment(entry.day),
        'party': entry.name,
        'note': entry.note,
        'label': _label(entry),
        'source': 'manual',
        // It explains money the amount had already lost or gained.
        'already_counted': !entry.wasTyped,
      }),
      if (entry.wasExpected || entry.paidBack > 0 || entry.labels.isNotEmpty)
        Change.put('corrections', {
          'entry_id': id,
          'was_expected': entry.wasExpected,
          'paid_back_minor': entry.paidBack,
          'tags': entry.labels,
        }),
      ..._category(entry),
    ];
  }

  /// Only what is different from what the server knows. What the messages said stays as it was, beside it.
  List<Change> _correct(Entry entry) {
    final known = _saved.entries[entry.id]!;
    _saved.entries[entry.id] = entry;
    final hasMoved = known.kind != entry.kind || known.account != entry.account || known.toAccount != entry.toAccount;
    final sameParts = _partsText(known) == _partsText(entry);
    final changed = {
      // A split is the person's choice of spending, so a new reading never makes it a move (T13).
      if (hasMoved || (entry.isSplit && !known.isSplit)) ..._places(entry),
      // In taka, so that it also works for a purchase in dollars.
      if (known.wholeAmount != entry.wholeAmount) 'taka_minor': entry.wholeAmount,
      if (known.day != entry.day) 'happened_at': _moment(entry.day),
      if (known.name != entry.name) 'party': entry.name,
      if (known.note != entry.note) 'note': entry.note,
      // A friend's share may be money in again, and then that label has to go.
      if (_label(known) != _label(entry) || _wereHeld.contains(entry.id))
        'label': _newMoney.contains(entry.id) ? 'other' : _label(entry),
    };
    // The shop's own row says so already, for this entry and every other one from there.
    final isSortedByShop = known.category == 'Not sorted' && _after.learned[entry.name] == entry.category;
    if (isSortedByShop &&
        changed.isEmpty &&
        sameParts &&
        known.paidBack == entry.paidBack &&
        listEquals(known.labels, entry.labels)) {
      return const [];
    }
    return [
      Change.put('corrections', {
        'entry_id': _saved.entry(entry.id),
        ...changed,
        'changed': changed.keys.toList(),
        'paid_back_minor': entry.paidBack,
        'was_expected': entry.wasExpected,
        'tags': entry.labels,
        'deleted_at': null,
      }),
      if (known.category != entry.category || known.kind != entry.kind || !sameParts) ..._category(entry),
    ];
  }

  /// One row for the entry's own category, which holds the rest, and one for each other part of a split (T13).
  List<Change> _category(Entry entry) {
    final id = _saved.entry(entry.id);
    final isSpent = entry.kind == EntryKind.spent;
    return [
      Change.delete('entry_categories', {'entry_id': id}),
      if (isSpent && entry.category != 'Not sorted')
        Change.add('entry_categories', {
          'entry_id': id,
          'category': entry.category,
          'amount_minor': entry.wholeAmount,
          'is_rest': true,
        }),
      if (isSpent)
        for (final part in entry.parts)
          Change.add('entry_categories', {
            'entry_id': id,
            'category': part.category,
            'amount_minor': part.amount,
            'is_rest': false,
            'linked_entry_id': part.goesWith == null ? null : _saved.entry(part.goesWith!),
          }),
    ];
  }

  static String _partsText(Entry entry) =>
      [for (final p in entry.parts) '${p.category}:${p.amount}:${p.goesWith}'].join('|');

  /// The kind and the two sides, as the database calls them.
  Map<String, Object?> _places(Entry entry) {
    final account = _saved.accountOrNull(entry.account);
    final other = _saved.accountOrNull(entry.toAccount);
    final to = _after.accountCalled(entry.toAccount ?? '');
    return switch (entry.kind) {
      EntryKind.spent => {'kind': 'spend', 'from_account': account, 'to_account': null},
      EntryKind.income => {'kind': 'money_in', 'from_account': null, 'to_account': account},
      EntryKind.moved => {
        'kind': account == null
            ? 'transfer_in'
            : other == null
            ? 'transfer_out'
            : to?.kind == AccountKind.card
            ? 'card_payment'
            : to?.kind == AccountKind.cash
            ? 'cash_withdrawal'
            : 'transfer',
        'from_account': account,
        'to_account': other,
      },
    };
  }

  static String? _label(Entry entry) => switch ((entry.interest, entry.fee)) {
    (Interest.added, _) => 'interest',
    (Interest.charged, _) => 'interest_charged',
    (Interest.givenAway, _) => 'interest_given',
    (_, Fee.yearly) => 'yearly_fee',
    (_, Fee.other) => 'other_fee',
    _ => entry.loan?.name,
  };

  /// Noon in Dhaka, so the day is the same whichever way it is read.
  static String _moment(DateTime day) => '${dateText(day)}T06:00:00Z';
}
