import '../money/entry.dart';

/// The entries as a spreadsheet file (CSV), newest first.
String entriesFile(List<Entry> entries) => [
  'Date,Kind,Name,Category,Amount (taka),Paid back (taka),Account,To account,Note',
  for (final entry in latestFirst(entries))
    [
      entry.day.toIso8601String().substring(0, 10),
      switch (entry.kind) {
        EntryKind.spent => 'Spent',
        EntryKind.income => 'Income',
        EntryKind.moved => 'Moved',
      },
      _cell(entry.name),
      _cell(entry.category),
      _taka(entry.wholeAmount),
      _taka(entry.paidBack),
      _cell(entry.account),
      _cell(entry.toAccount ?? ''),
      _cell(entry.note),
    ].join(','),
  '',
].join('\r\n');

String _taka(int poisha) => (poisha / 100).toStringAsFixed(2);

/// Quotes keep commas inside a cell. A name that starts like a formula gets a quote mark in front, because a
/// spreadsheet would run it, and names come from messages other people write.
String _cell(String words) {
  final safe = RegExp(r'^[=+\-@\t\r]').hasMatch(words) ? "'$words" : words;
  return '"${safe.replaceAll('"', '""')}"';
}
