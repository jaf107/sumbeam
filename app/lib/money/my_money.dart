import 'account.dart';
import 'coming_up.dart';
import 'entry.dart';

/// Everything the screens show. They don't care where it came from: made-up data, the phone or the server.
class MyMoney {
  const MyMoney({
    required this.today,
    required this.accounts,
    required this.entries,
    required this.comingUp,
    this.invested = 0,
    this.waitingInInbox = 0,
    this.waitingAmount = 0,
    this.problem,
  });

  final DateTime today;
  final List<Account> accounts;
  final List<Entry> entries;
  final List<ComingUp> comingUp;
  final int invested;
  final int waitingInInbox;

  /// The money in unanswered questions. It isn't in any total yet, and the screens say so.
  final int waitingAmount;

  /// Something that stops entries from arriving, in the person's words. Null when all is well.
  final String? problem;
}
