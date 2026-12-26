import '../money/days.dart';
import '../money/entry.dart';
import '../money/source.dart';
import 'rows.dart';

/// Whether emails and SMS still come in, and what they brought in the last 90 days.
List<Source> readSources(Tables tables, List<Entry> entries, DateTime today) {
  final gmail = tables.gmail;
  final sms = tables['settings'].firstOrNull?.textOrNull('sms');

  Source source(SourceKind kind, SourceState state) {
    final channel = kind == SourceKind.sms ? 'sms' : 'email';
    final times = [
      for (final row in tables['entry_messages'])
        if (row['messages'] case {'channel': final String from, 'received_at': final String at} when from == channel)
          DateTime.parse(at),
    ]..sort();
    final last = times.lastOrNull;
    return Source(
      kind: kind,
      state: state,
      latest: last == null ? '' : _when(last, today),
      since: last == null ? '' : dhakaDay(last).longName,
      found: _found(entries, kind, today),
    );
  }

  return [
    if (gmail != null)
      source(SourceKind.gmail, gmail['last_error'] == 'reconnect' ? SourceState.stopped : SourceState.working),
    if (sms != null)
      source(SourceKind.sms, switch (sms) {
        'working' => SourceState.working,
        'not_set_up' => SourceState.notSetUp,
        _ => SourceState.turnedOff,
      }),
  ];
}

/// "today at 2:14 pm", or "23 December".
String _when(DateTime moment, DateTime today) {
  if (dhakaDay(moment) != today) return dhakaDay(moment).longName;
  final there = moment.toUtc().add(const Duration(hours: 6));
  final hour = there.hour % 12 == 0 ? 12 : there.hour % 12;
  return 'today at $hour:${'${there.minute}'.padLeft(2, '0')} ${there.hour < 12 ? 'am' : 'pm'}';
}

/// Each account, and how many entries came from it this way. The most first.
List<(String, int)> _found(List<Entry> entries, SourceKind kind, DateTime today) {
  final own = kind == SourceKind.sms ? EntrySource.sms : EntrySource.email;
  final counts = <String, int>{};
  for (final entry in entries) {
    final isFromHere = entry.source == own || entry.source == EntrySource.emailAndSms;
    if (isFromHere && entry.day.isAfter(today.plusDays(-90))) {
      counts[entry.account] = (counts[entry.account] ?? 0) + 1;
    }
  }
  return [for (final MapEntry(:key, :value) in counts.entries) (key, value)]..sort((a, b) => b.$2.compareTo(a.$2));
}
