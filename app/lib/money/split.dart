import '../look/icons.dart';
import '../look/tone.dart';
import 'days.dart';
import 'entry.dart';
import 'my_money.dart';
import 'question.dart';
import 'taka.dart';

/// Splitting an entry into parts, each with its own category (T13). The entry's own category holds the rest.
extension Splits on MyMoney {
  /// The most one part may be, so that the entry's own category keeps something. [part] is the one being changed.
  int mostFor(Entry entry, {Part? part}) =>
      entry.amount -
      entry.parts.where((p) => p.category != part?.category).fold<int>(0, (sum, p) => sum + p.amount) -
      1;

  /// Other spending within 30 days either side, nearest first, that a part may go with.
  List<Entry> linkChoices(Entry entry) {
    final near = entries.where(
      (e) => e.id != entry.id && e.kind == EntryKind.spent && e.day.difference(entry.day).inDays.abs() <= 30,
    );
    return (near.toList()..sort(
          (a, b) => a.day.difference(entry.day).inDays.abs().compareTo(b.day.difference(entry.day).inDays.abs()),
        ))
        .take(8)
        .toList();
  }

  /// The parts of other entries that go with [entry], and the entry each is part of.
  List<(Entry, Part)> goingWith(Entry entry) => [
    for (final other in entries)
      for (final part in other.parts)
        if (part.goesWith == entry.id) (other, part),
  ];
}

/// The id of the question about [entry]'s parts being more than the entry. The app asks it by itself.
String partsQuestion(Entry entry) => 'parts:${entry.id}';

bool isPartsQuestion(String id) => id.startsWith('parts:');

/// Asks about each split entry whose other parts are more than it counts, after a better reading, a payback, a
/// refund or parts added on two devices. The parts are never trimmed without asking.
List<Question> partsQuestions(List<Entry> entries) => [
  for (final entry in entries)
    if (entry.partsTooMuch) _ask(entry),
];

Question _ask(Entry entry) {
  final others = entry.amount - entry.rest;
  return Question(
    id: partsQuestion(entry),
    title: '${entry.shownName} is now ${showTaka(entry.amount)}. The other parts are ${showTaka(others)}.',
    short: '${entry.shownName}: parts too much',
    icon: AppIcon.split,
    tone: Tone.nothing,
    amount: showTaka(entry.amount),
    when: entry.day.shortName,
    facts: [(AppIcon.calendar, entry.day.shortName), (AppIcon.wallet, entry.account)],
    detail: 'Counts as ${entry.category} until answered.',
    account: entry.account,
    answers: [
      Answer(
        'Make it one again',
        icon: AppIcon.back,
        detail: 'All ${entry.category}',
        effect: Effect.none,
        done: 'Split removed',
        change: EntryChange(entry.id, unsplit: true),
      ),
      Answer(
        'Change the parts',
        icon: AppIcon.split,
        detail: 'Opens the split',
        effect: Effect.none,
        done: 'Opened the split',
        change: EntryChange(entry.id),
        needs: Needs.parts,
      ),
    ],
  );
}
