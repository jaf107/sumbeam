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

void askToDelete(BuildContext context) => showQuestion(
  context,
  title: 'Delete everything for good?',
  text: 'There is no copy to get back afterwards.',
  firstIsMain: true,
  destructive: 'Delete it',
  answers: [
    ('Keep my account', () {}),
    ('Delete it', () => _leaveAfter(context, ServerScope.of(context).deleteAccount)),
  ],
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
