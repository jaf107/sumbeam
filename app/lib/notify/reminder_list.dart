import '../money/coming_up.dart';
import '../money/my_money.dart';
import '../money/quiet.dart';
import '../settings/settings.dart';

/// One reminder the phone shows by itself. Never with an amount, since it shows on the lock screen (S18).
typedef Reminder = ({DateTime at, String title, String text, bool everyDay});

/// Bills and late money are told in the morning.
const _morning = 9;

/// Every reminder that should still come, soonest first. [now] is the phone's own time.
List<Reminder> remindersFor(MyMoney money, DateTime now) {
  final on = money.settings.notices;
  DateTime morning(DateTime day, int plusDays) => DateTime(day.year, day.month, day.day + plusDays, _morning);
  final questions = money.openQuestions.length;
  final all = <Reminder>[
    for (final bill in money.goingOut)
      if (on.contains(bill.kind == ComingKind.cardBill ? NoticeAbout.cardBill : NoticeAbout.otherBill) &&
          (bill.kind == ComingKind.bill || bill.kind == ComingKind.cardBill))
        (at: morning(bill.day, -1), title: bill.name, text: '${bill.name} is due tomorrow.', everyDay: false),
    // A card bill also 5 days before (CC6). goingOut drops it once fully paid.
    for (final bill in money.goingOut)
      if (bill.kind == ComingKind.cardBill && on.contains(NoticeAbout.cardBill))
        (at: morning(bill.day, -5), title: bill.name, text: '${bill.name} is due in 5 days.', everyDay: false),
    if (on.contains(NoticeAbout.expectedMoney))
      for (final one in money.comingIn)
        // While the Inbox asks about it, nothing is called late (E16).
        if (one.when case final due? when !money.isAskedAbout(one.name))
          (at: morning(due.day, 1), title: one.name, text: '${one.name} hasn’t come yet.', everyDay: false),
    // On the day a bank would go quiet. Messages that came while Sumbeam was closed aren't known yet, so it asks.
    if (on.contains(NoticeAbout.bankQuiet))
      for (final quiet in money.comingQuiet(money.today))
        (at: morning(quiet.today, 0), title: quiet.account.name, text: quietWords(quiet), everyDay: false),
  ].where((reminder) => reminder.at.isAfter(now)).toList()..sort((a, b) => a.at.compareTo(b.at));
  if (on.contains(NoticeAbout.questions) && questions > 0) {
    final (hour, minute) = clockTime(money.settings.asksAt);
    var at = DateTime(now.year, now.month, now.day, hour, minute);
    if (!at.isAfter(now)) at = DateTime(now.year, now.month, now.day + 1, hour, minute);
    final words = questions == 1 ? '1 question waits' : '$questions questions wait';
    all.insert(0, (at: at, title: 'Inbox', text: '$words in your Inbox.', everyDay: true));
  }
  return all;
}

/// "9:00 pm" becomes (21, 0).
(int, int) clockTime(String time) {
  final [clock, half] = time.split(' ');
  final [hour, minute] = clock.split(':').map(int.parse).toList();
  return (hour % 12 + (half == 'pm' ? 12 : 0), minute);
}

/// "No messages from Bank B for 9 days?" As a question, since a message may have come that Sumbeam hasn't read yet.
String quietWords(Quiet quiet) => '${quiet.title}?';
