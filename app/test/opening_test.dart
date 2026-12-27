import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/app.dart';
import 'package:sumbeam/lock/kept_on_phone.dart';
import 'package:sumbeam/lock/lock.dart';
import 'package:sumbeam/made_up/made_up_server.dart';
import 'package:sumbeam/money/money_store.dart';
import 'package:sumbeam/money/my_money.dart';
import 'package:sumbeam/server/server.dart';

import 'support.dart';

/// Someone who was signed in when Sumbeam closed.
class _SignedIn extends MadeUpServer {
  _SignedIn({this.gmail, this.problem}) : super(speed: Duration.zero);

  GmailAnswer? gmail;
  ServerProblem? problem;
  bool _isSignedIn = true;
  late void Function(String because) _onSignInEnded;

  void endSignIn() => _onSignInEnded('You were signed out.');

  @override
  bool get isSignedIn => _isSignedIn;

  @override
  void follow(MoneyStore store, {required void Function(String because) onSignInEnded}) {
    super.follow(store, onSignInEnded: onSignInEnded);
    _onSignInEnded = onSignInEnded;
  }

  @override
  Future<GmailAnswer?> finishGmail() async => gmail;

  @override
  Future<MyMoney> loadMoney() async {
    if (problem case final problem?) throw problem;
    return super.loadMoney();
  }
}

Future<void> _open(WidgetTester tester, _SignedIn server, {String? step, bool hasPasscode = false}) async {
  final kept = KeptWhileOpen();
  if (step != null) kept.write('setup-step', step);
  if (hasPasscode) await Lock(kept, rounds: 1).choose('274910');
  await tester.pumpWidget(SumbeamApp(server: server, kept: kept, lock: Lock(kept, rounds: 1)));
  await tester.pumpAndSettle();
}

Future<void> _unlock(WidgetTester tester) async {
  for (final digit in '274910'.split('')) {
    await tester.tap(button(digit));
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadFonts);

  testWidgets('it opens behind the lock, and nothing shows before the passcode', (tester) async {
    await _open(tester, _SignedIn(), hasPasscode: true);
    expect(find.text('Sumbeam is locked'), findsOneWidget);
    expect(button(RegExp('৳')), findsNothing);
    await _unlock(tester);
    expect(words('You have'), findsOneWidget);
  });

  testWidgets('back from Google during the setup, only the passcode is left', (tester) async {
    await _open(tester, _SignedIn(gmail: GmailAnswer.allowed), step: 'gmail');
    expect(find.text('Lock Sumbeam'), findsOneWidget);
    await tap(tester, 'Back');
    expect(find.text('Gmail is connected'), findsOneWidget, reason: 'also when Sumbeam was loaded again in between');
    await tap(tester, 'Back');
    expect(find.text('What’s your email?'), findsOneWidget);
    await tap(tester, 'Send the code');
    expect(find.text('Gmail is connected'), findsOneWidget);
  });

  testWidgets('without the permission, it says so', (tester) async {
    await _open(tester, _SignedIn(gmail: GmailAnswer.refused), step: 'gmail');
    expect(find.text('Gmail isn’t connected'), findsOneWidget);
  });

  testWidgets('a setup that was left goes on at the same step', (tester) async {
    await _open(tester, _SignedIn(), step: 'otherMailbox');
    expect(find.text('Only Gmail works for now'), findsOneWidget);
  });

  testWidgets('a setup left at a step that is gone only needs its passcode', (tester) async {
    await _open(tester, _SignedIn(), step: 'bkash');
    expect(find.text('Lock Sumbeam'), findsOneWidget);
  });

  testWidgets('without a passcode or a step, it asks for a new passcode first', (tester) async {
    await _open(tester, _SignedIn(), step: 'back');
    expect(find.text('Everything is back'), findsOneWidget);
    expect(words('You have'), findsNothing);
  });

  testWidgets('without internet it can be tried again', (tester) async {
    final server = _SignedIn(problem: ServerProblem.noInternet);
    await _open(tester, server, hasPasscode: true);
    await _unlock(tester);
    expect(find.text('Sumbeam can’t open yet'), findsOneWidget);
    server.problem = null;
    await tap(tester, 'Try again');
    expect(words('You have'), findsOneWidget);
  });

  testWidgets('signed out from elsewhere, it forgets the money and asks to sign in', (tester) async {
    final server = _SignedIn();
    await _open(tester, server, hasPasscode: true);
    await _unlock(tester);
    server.endSignIn();
    await tester.pumpAndSettle();
    expect(find.text('Sign in to open Sumbeam'), findsOneWidget);
    expect(words('You have'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    final ended = _SignedIn(problem: const ServerProblem('You were signed out.'));
    await _open(tester, ended, hasPasscode: true);
    ended._isSignedIn = false;
    await _unlock(tester);
    await tap(tester, 'Try again');
    expect(find.text('Sign in to open Sumbeam'), findsOneWidget);
  });
}
