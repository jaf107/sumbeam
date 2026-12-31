import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/app.dart';
import 'package:sumbeam/lock/kept_on_phone.dart';
import 'package:sumbeam/lock/lock.dart';
import 'package:sumbeam/made_up/made_up_server.dart';
import 'package:sumbeam/money/money_store.dart';
import 'package:sumbeam/money/my_money.dart';
import 'package:sumbeam/money/source.dart';
import 'package:sumbeam/server/server.dart';
import 'package:sumbeam/settings/settings.dart';

import 'support.dart';

/// Someone who was signed in when Sumbeam closed.
class _SignedIn extends MadeUpServer {
  _SignedIn({this.gmail, this.connected, this.problem}) : super(speed: Duration.zero);

  GmailAnswer? gmail;
  ({SignIn way, String? problem})? connected;
  Object? problem;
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
  Future<({SignIn way, String? problem})?> finishConnecting() async => connected;

  @override
  Future<MyMoney> loadMoney() async {
    if (problem case final problem?) throw problem; // ignore: only_throw_errors
    return super.loadMoney();
  }
}

/// Someone who left for Google's page to sign in, and is back. [who] is null when they cancelled.
class _BackFromGoogle extends MadeUpServer {
  _BackFromGoogle(this.who) : super(speed: Duration.zero);

  final SignedIn? who;
  bool _isBack = true;

  @override
  bool get isBackFromSignIn => _isBack;

  @override
  Future<SignedIn?> finishSignIn() async {
    _isBack = false;
    return who ?? (throw const ServerProblem('Google didn’t finish.'));
  }
}

/// The web app, where choosing Google leaves the page.
class _LeavesForGoogle extends _SignedIn {
  final asked = <String>[];

  @override
  Future<Set<SignIn>> waysIn() async => {SignIn.google, SignIn.email};

  @override
  Future<void> signOut({bool evenIfUnsaved = false}) async => asked.add('sign out');

  @override
  Future<SignedIn?> signInWith(SignIn way) async {
    asked.add(way.name);
    return null;
  }
}

Future<KeptOnPhone> _open(WidgetTester tester, Server server, {String? step, bool hasPasscode = false}) async {
  final kept = KeptWhileOpen();
  if (step != null) kept.write('setup-step', step);
  if (hasPasscode) await Lock(kept, rounds: 1).choose('274910');
  await tester.pumpWidget(SumbeamApp(server: server, kept: kept, lock: Lock(kept, rounds: 1)));
  await tester.pumpAndSettle();
  return kept;
}

Future<void> _unlock(WidgetTester tester) async {
  for (final digit in '274910'.split('')) {
    await tester.tap(button(digit));
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

/// Signed in, with a Gmail that another device connected and that stopped since.
class _StoppedGmail extends _SignedIn {
  @override
  Future<MyMoney> loadMoney() async {
    final money = await super.loadMoney();
    return money.copyWith(
      sources: const [Source(kind: SourceKind.gmail, state: SourceState.stopped, since: '23 December')],
    );
  }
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

  testWidgets('without a lock, it opens on Home', (tester) async {
    await _open(tester, _SignedIn());
    expect(words('You have'), findsOneWidget);
  });

  testWidgets('back from Google during the setup, nothing is left to ask', (tester) async {
    final kept = await _open(tester, _SignedIn(gmail: GmailAnswer.allowed), step: 'gmail');
    expect(words('You have'), findsOneWidget);
    expect(words('Gmail is connected'), findsOneWidget);
    expect(kept.read('setup-step'), isNull, reason: 'so it opens on Home the next time too');
  });

  testWidgets('without the permission, it says so', (tester) async {
    await _open(tester, _SignedIn(gmail: GmailAnswer.refused), step: 'gmail');
    expect(find.text('Gmail isn’t connected'), findsOneWidget);
  });

  testWidgets('a setup that was left goes on at the same step', (tester) async {
    await _open(tester, _SignedIn(), step: 'otherMailbox');
    expect(find.text('Only Gmail works for now'), findsOneWidget);
  });

  testWidgets('a setup left at a step that is gone is done', (tester) async {
    for (final step in ['bkash', 'lock', 'choosePasscode']) {
      await tester.pumpWidget(const SizedBox());
      final kept = await _open(tester, _SignedIn(), step: step);
      expect(words('You have'), findsOneWidget, reason: step);
      expect(kept.read('setup-step'), isNull);
    }
  });

  testWidgets('someone who left right after signing in again sees what came back', (tester) async {
    await _open(tester, _SignedIn(), step: 'back');
    expect(find.text('Everything is back'), findsOneWidget);
    expect(words('You have'), findsNothing);
  });

  testWidgets('in the Android app, what came back says where to reconnect Gmail, and only goes on', (tester) async {
    androidApp();
    await _open(tester, _StoppedGmail(), step: 'back');
    expect(find.textContaining('Reconnect it at sumbeam.app'), findsOneWidget);
    expect(button('Connect Gmail again'), findsNothing);
    expect(button('Not now'), findsNothing);
    expect(button('Continue'), findsOneWidget);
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

  testWidgets('a fault on the device shows a problem and can be tried again', (tester) async {
    final server = _SignedIn(problem: StateError('invented fault'));
    await _open(tester, server);
    expect(find.text('Sumbeam can’t open yet'), findsOneWidget);
    expect(find.text('Something went wrong. Try again.'), findsOneWidget);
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

  testWidgets('back from Google, a new account is offered the setup', (tester) async {
    for (final step in ['welcome', 'signIn']) {
      await tester.pumpWidget(const SizedBox());
      await _open(tester, _BackFromGoogle(const SignedIn(isNew: true)), step: step);
      expect(find.text('You’re new here'), findsOneWidget, reason: step);
    }
  });

  testWidgets('back from Google, an account that exists opens Home', (tester) async {
    const who = SignedIn(isNew: false, hasGmail: true, justConnected: SignIn.google);
    await _open(tester, _BackFromGoogle(who), step: 'welcome');
    expect(words('You have'), findsOneWidget);
    expect(find.text('Google is now connected to this account'), findsOneWidget);
  });

  testWidgets('after cancelling at Google, the same page says so and leads back', (tester) async {
    await _open(tester, _BackFromGoogle(null), step: 'signIn');
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Google didn’t finish.'), findsOneWidget);
    await tap(tester, 'Back');
    expect(button('Continue with email'), findsOneWidget);
  });

  testWidgets('going back to use Google signs the first account out, and finds the page again', (tester) async {
    final server = _LeavesForGoogle();
    final kept = await _open(tester, server, step: 'newHere');
    await tap(tester, 'Use another account');
    await tap(tester, 'Continue with Google');
    expect(server.asked, ['sign out', 'Google']);
    expect(kept.read('setup-step'), 'welcome');
  });

  testWidgets('back from connecting Google, it opens behind the lock and says how it went', (tester) async {
    for (final (problem, says) in [(null, 'Google is connected'), ('It opens another account.', null)]) {
      await tester.pumpWidget(const SizedBox());
      await _open(tester, _SignedIn(connected: (way: SignIn.google, problem: problem)), hasPasscode: true);
      expect(find.text('Sumbeam is locked'), findsOneWidget);
      await _unlock(tester);
      expect(words(says ?? problem!), findsOneWidget);
    }
  });
}
