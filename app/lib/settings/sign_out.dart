import 'package:flutter/widgets.dart';

import '../money/money_store.dart';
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
