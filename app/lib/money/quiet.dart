import 'account.dart';
import 'days.dart';
import 'entry.dart';
import 'my_money.dart';
import 'source.dart';

/// A bank that writes often, and has written nothing for much longer than it usually does. Payments may be missing.
class Quiet {
  const Quiet({
    required this.account,
    required this.kind,
    required this.last,
    required this.usualGap,
    required this.today,
  });

  final Account account;
  final SourceKind kind;

  /// The day of its last message.
  final DateTime last;

  /// Days between two of its messages, as it mostly is.
  final int usualGap;
  final DateTime today;

  int get days => today.difference(last).inDays;

  /// Stays the same when the person renames the account. "Stop asking" keeps this.
  String get id => '${account.key.isEmpty ? account.name : account.key}:${kind.name}';

  /// "I didn't use it" keeps this. A newer message, and then a new quiet spell, gives another one.
  String get spell => '$id@${last.toIso8601String().substring(0, 10)}';

  String get title => 'No messages from ${account.name} for $days days';

  /// "Email" or "SMS".
  String get way => kind == SourceKind.sms ? 'SMS' : 'Email';
  String get usually => 'It usually sends one every ${usualGap == 1 ? 'day' : '$usualGap days'}.';
}

/// It asks only after so many days with messages, so a new account never asks.
const _fewestDays = 6;

/// Quiet means at least this many days, and at least [_timesUsual] its usual gap.
const _shortestQuiet = 7;
const _timesUsual = 3;

extension QuietSources on MyMoney {
  /// The banks that went quiet by [today], unless the person answered. One for each account and way at most. Accounts
  /// the person removed are no longer in [accounts], so they never ask. The reminders on the phone use this too.
  List<Quiet> quietSources(DateTime today) => [
    for (final (quiet, quietOn) in _rhythms(today))
      if (!today.isBefore(quietOn)) quiet,
  ];

  /// The banks that aren't quiet yet, each as it will be on the day it goes quiet if nothing comes before. The phone
  /// plans a reminder for that day.
  List<Quiet> comingQuiet(DateTime today) => [
    for (final (quiet, quietOn) in _rhythms(today))
      if (today.isBefore(quietOn))
        Quiet(account: quiet.account, kind: quiet.kind, last: quiet.last, usualGap: quiet.usualGap, today: quietOn),
  ];

  /// Each open bank and way with a rhythm, with the day it goes quiet, unless the person answered. A closed card
  /// writes nothing on purpose.
  List<(Quiet, DateTime)> _rhythms(DateTime today) => [
    for (final account in accounts.where((a) => !a.isClosed))
      for (final kind in SourceKind.values)
        if (sourceOf(kind).isWorking)
          if (_rhythm(account, kind, today) case final found?)
            if (!settings.notQuiet.contains(found.$1.id) && !settings.notQuiet.contains(found.$1.spell)) found,
  ];

  /// "Stop asking" for good, or "I didn't use it" until the next quiet spell.
  MyMoney withQuietAnswered(Quiet quiet, {required bool forGood}) =>
      copyWith(settings: settings.copyWith(notQuiet: {...settings.notQuiet, forGood ? quiet.id : quiet.spell}));

  (Quiet, DateTime)? _rhythm(Account account, SourceKind kind, DateTime today) {
    final own = kind == SourceKind.sms ? EntrySource.sms : EntrySource.email;
    final days = {
      for (final e in entries)
        if (e.account == account.name && (e.source == own || e.source == EntrySource.emailAndSms))
          if (!e.day.isAfter(today)) e.day,
    }.toList()..sort();
    if (days.length < _fewestDays) return null;
    // ponytail: the median of the last 20 gaps. A bank whose rhythm changes slowly may ask once too early.
    final gaps = [for (var i = 1; i < days.length; i++) days[i].difference(days[i - 1]).inDays];
    final recent = (gaps.length > 20 ? gaps.sublist(gaps.length - 20) : gaps)..sort();
    final usual = recent[recent.length ~/ 2];
    final quiet = Quiet(account: account, kind: kind, last: days.last, usualGap: usual, today: today);
    final needed = usual * _timesUsual < _shortestQuiet ? _shortestQuiet : usual * _timesUsual;
    return (quiet, days.last.plusDays(needed));
  }
}
