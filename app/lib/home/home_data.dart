import '../money/account.dart';
import '../money/coming_up.dart';
import '../money/entry.dart';

/// Everything Home needs to know. It doesn't care where this came from: made-up data, the phone or the server.
class HomeData {
  const HomeData({
    required this.today,
    required this.accounts,
    required this.entries,
    required this.comingUp,
    this.invested = 0,
    this.waitingInInbox = 0,
    this.problem,
  });

  final DateTime today;
  final List<Account> accounts;
  final List<Entry> entries;
  final List<ComingUp> comingUp;
  final int invested;
  final int waitingInInbox;

  /// Something that stops entries from arriving, in the person's words. Null when all is well.
  final String? problem;
}
