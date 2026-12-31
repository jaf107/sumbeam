import 'package:flutter/widgets.dart';

import '../money/money_store.dart';
import '../money/taka.dart';
import '../server/server.dart';
import '../server/server_scope.dart';
import '../shared/choice_sheet.dart';
import '../shared/room.dart';

void askToSignOut(BuildContext context) => showQuestion(
  context,
  title: 'Sign out?',
  text:
      'Your entries leave this ${RoomScope.deviceName(context)} and stay in your account. New emails and SMS keep coming in.',
  firstIsMain: true,
  destructive: 'Sign out',
  answers: [('Sign out', () => _leaveAfter(context, ServerScope.of(context).signOut)), ('Stay signed in', () {})],
);

/// A guest's entries are only on this device, so leaving deletes them (P3). The lock asks first, if it is on.
void askToDeleteEverything(BuildContext context) {
  final count = MoneyScope.read(context).now.entries.length;
  showQuestion(
    context,
    title: 'Delete everything on this ${RoomScope.deviceName(context)}?',
    text:
        'Your ${digits(count * 100)} ${count == 1 ? 'entry' : 'entries'}, accounts and Gmail connection. Nobody can bring them back.',
    firstIsMain: true,
    destructive: 'Delete everything',
    answers: [
      ('Delete everything', () => _leaveAfter(context, () => ServerScope.of(context).signOut(evenIfUnsaved: true))),
      ('Keep them', () {}),
    ],
  );
}

/// Leaves only when the server has done its part, so nobody thinks their account is gone when it isn't.
Future<void> _leaveAfter(BuildContext context, Future<void> Function() work) async {
  final store = MoneyScope.read(context);
  try {
    await work();
    if (context.mounted) ServerScope.leave(context);
  } on ServerProblem catch (problem) {
    store.say(problem.message);
  }
}
