import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../server/server.dart';
import '../server/server_scope.dart';
import '../settings/settings.dart';
import '../shared/above_buttons.dart';
import '../shared/big_button.dart';
import '../shared/link_button.dart';
import '../shared/small_parts.dart';
import '../shared/text_box.dart';
import 'busy.dart';
import 'setup_page.dart';

/// Apple, Google or email. Only the ways that work today are shown.
class SignInChoicePage extends StatefulWidget {
  const SignInChoicePage({
    super.key,
    required this.isNew,
    this.reason,
    required this.onBack,
    required this.onStart,
    required this.onEmail,
    required this.onSignedIn,
  });

  final bool isNew;

  /// Why the person has to sign in again, if they were signed out.
  final String? reason;
  final VoidCallback? onBack;

  /// Runs before signing in.
  final Future<void> Function() onStart;
  final VoidCallback onEmail;
  final Future<void> Function(SignedIn who) onSignedIn;

  @override
  State<SignInChoicePage> createState() => _SignInChoicePageState();
}

class _SignInChoicePageState extends State<SignInChoicePage> with Busy {
  /// Just back from Google's page, for example. Then the person doesn't have to choose again.
  late bool _isFinishing = ServerScope.of(context).isBackFromSignIn;

  /// Null until the server has said it.
  Set<SignIn>? _ways;

  @override
  void initState() {
    super.initState();
    _findWays();
    if (_isFinishing) _finish();
  }

  Future<void> _findWays() async {
    final ways = await ServerScope.of(context).waysIn();
    if (mounted) setState(() => _ways = ways);
  }

  Future<void> _finish() async {
    await ask(() async => _go(await ServerScope.of(context).finishSignIn()));
    if (mounted) setState(() => _isFinishing = false);
  }

  void _signInWith(SignIn way) => ask(() async {
    final server = ServerScope.of(context);
    await widget.onStart();
    await _go(await server.signInWith(way));
  });

  Future<void> _go(SignedIn? who) async {
    if (who != null && mounted) await widget.onSignedIn(who);
  }

  @override
  Widget build(BuildContext context) {
    if (_isFinishing) {
      return const SetupPage(icon: AppIcon.clock, title: 'Signing you in', text: 'This takes a moment.', buttons: []);
    }
    final others = [
      for (final way in SignIn.values)
        if (way != SignIn.email && (_ways?.contains(way) ?? false)) way,
    ];
    return SetupPage(
      onBack: widget.onBack,
      icon: AppIcon.lock,
      title: widget.isNew
          ? 'Create your account'
          : widget.reason == null
          ? 'Welcome back'
          : 'Sign in to open Sumbeam',
      text: widget.isNew
          ? 'This keeps your entries safe if you lose your phone. It doesn’t open your email. You choose that next.'
          : widget.reason ?? 'Use what you used last time.',
      problem: problem,
      // Next to nothing goes wrong here, and in a wide window the room would push the button away from the text.
      mayFail: !AboveButtons.isWide(context),
      buttons: [
        // Keeps a place for Google's button, so the one for email isn't pushed away under a finger.
        if (_ways == null)
          Visibility(
            visible: false,
            maintainSize: true,
            maintainAnimation: true,
            maintainState: true,
            child: BigButton('Continue with ${SignIn.google.name}', onTap: null),
          ),
        for (final (i, way) in others.indexed)
          BigButton('Continue with ${way.name}', isMain: i == 0, onTap: isBusy ? null : () => _signInWith(way)),
        BigButton(
          widget.isNew ? 'Sign up with email' : 'Sign in with email',
          isMain: others.isEmpty,
          onTap: isBusy ? null : widget.onEmail,
        ),
      ],
    );
  }
}

class TypeEmailPage extends StatefulWidget {
  const TypeEmailPage({
    super.key,
    this.start = '',
    this.signedInAs,
    this.onStillSignedIn,
    this.onOtherEmail,
    this.forThisAccount = false,
    required this.onBack,
    required this.onSent,
  });

  final String start;

  /// For someone who came back to this page after signing in. The same address again needs no new code.
  final String? signedInAs;
  final VoidCallback? onStillSignedIn;

  /// Runs before the code goes to another address.
  final Future<void> Function()? onOtherEmail;

  /// Adds the email to the account that is open, instead of signing in.
  final bool forThisAccount;
  final VoidCallback onBack;

  /// Gets the address the code went to.
  final ValueChanged<String> onSent;

  @override
  State<TypeEmailPage> createState() => _TypeEmailPageState();
}

class _TypeEmailPageState extends State<TypeEmailPage> with Busy {
  late final _typed = TextEditingController(text: widget.start);

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  void _send() {
    final email = _typed.text.trim();
    if (!RegExp(r'^\S+@\S+\.\S+$').hasMatch(email)) {
      return setState(() => problem = 'Type your whole email address.');
    }
    final signedInAs = widget.signedInAs;
    if (signedInAs != null && email.toLowerCase() == signedInAs.toLowerCase()) return widget.onStillSignedIn!();
    ask(() async {
      final server = ServerScope.of(context);
      if (signedInAs != null) await widget.onOtherEmail?.call();
      await server.sendCode(email, forThisAccount: widget.forThisAccount);
      if (mounted) widget.onSent(email);
    });
  }

  @override
  Widget build(BuildContext context) => SetupPage(
    onBack: widget.onBack,
    title: 'What’s your email?',
    text: 'We send a 6-digit code to check it’s yours. There’s no password to remember.',
    problem: problem,
    mayFail: true,
    buttons: [BigButton('Send the code', onTap: isBusy ? null : _send)],
    children: [
      TextBox(
        controller: _typed,
        label: 'Email',
        hint: 'you@example.com',
        startsOpen: true,
        typing: TextInputType.emailAddress,
        fillsIn: AutofillHints.email,
        onChanged: () => setState(() => problem = null),
        onDone: _send,
      ),
      Paragraph(
        'You can add another way to sign in later and keep the same account.',
        color: Look.of(context).quietInk,
      ),
    ],
  );
}

class TypeCodePage extends StatefulWidget {
  const TypeCodePage({
    super.key,
    required this.email,
    this.forThisAccount = false,
    required this.onBack,
    required this.onSignedIn,
  });

  final String email;
  final bool forThisAccount;
  final VoidCallback onBack;
  final Future<void> Function(SignedIn who) onSignedIn;

  @override
  State<TypeCodePage> createState() => _TypeCodePageState();
}

class _TypeCodePageState extends State<TypeCodePage> with Busy {
  final _typed = TextEditingController();

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  void _check() {
    // People copy a code with spaces around it.
    final code = _typed.text.replaceAll(RegExp(r'\D'), '');
    if (code.length != 6) return setState(() => problem = 'Type all 6 digits.');
    ask(() async {
      final who = await ServerScope.of(context).checkCode(widget.email, code, forThisAccount: widget.forThisAccount);
      if (mounted) await widget.onSignedIn(who);
    });
  }

  void _sendAgain() => ask(() async {
    await ServerScope.of(context).sendCode(widget.email, forThisAccount: widget.forThisAccount);
    _typed.clear();
    problem = 'A new code is on its way.';
  });

  @override
  Widget build(BuildContext context) => SetupPage(
    onBack: widget.onBack,
    title: 'Enter the code',
    text: 'We sent it to ${widget.email}. It works for 10 minutes.',
    problem: problem,
    mayFail: true,
    buttons: [
      BigButton('Continue', onTap: isBusy ? null : _check),
      LinkButton('Send it again', onTap: _sendAgain),
    ],
    children: [
      TextBox(
        controller: _typed,
        label: 'Code',
        hint: '6 digits',
        startsOpen: true,
        typing: TextInputType.number,
        // The keyboard then offers the code from the email.
        fillsIn: AutofillHints.oneTimeCode,
        onChanged: () => setState(() => problem = null),
        onDone: _check,
      ),
    ],
  );
}

/// For someone who used Sumbeam before.
class EverythingIsBackPage extends StatelessWidget {
  const EverythingIsBackPage({
    super.key,
    required this.onBack,
    required this.accounts,
    required this.gmailWorks,
    required this.needsSms,
    required this.justConnected,
    this.problem,
    required this.onContinue,
    required this.onLater,
  });

  final VoidCallback onBack;
  final int accounts;
  final bool gmailWorks;
  final bool needsSms;
  final SignIn? justConnected;

  /// Why Gmail couldn't be connected again just now.
  final String? problem;
  final VoidCallback onContinue;

  /// Goes on without connecting Gmail again.
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context) => SetupPage(
    onBack: onBack,
    title: 'Everything is back',
    text: 'Your accounts, entries and categories came with your account.',
    problem: problem,
    buttons: [
      BigButton(gmailWorks ? 'Continue' : 'Connect Gmail again', onTap: onContinue),
      if (!gmailWorks) LinkButton('Not now', onTap: onLater),
    ],
    children: [
      ListCard(
        children: [
          if (justConnected case final way?)
            FactRow(
              '${way.name} is now connected',
              'It has the same email as this account. You can remove it in Settings.',
              icon: AppIcon.check,
            ),
          FactRow(
            '$accounts ${accounts == 1 ? 'account' : 'accounts'} and all your entries',
            'Up to date as of today',
            icon: AppIcon.list,
          ),
          if (gmailWorks)
            const FactRow('Gmail is still connected', 'Nothing to do', icon: AppIcon.mail)
          else
            const FactRow(
              'Gmail needs connecting again',
              'Google ended the permission. New bank emails wait until you reconnect.',
              icon: AppIcon.mail,
              needsAnswer: true,
            ),
          if (needsSms)
            const FactRow(
              'SMS needs setting up on this phone',
              'It can’t move from your old one.',
              icon: AppIcon.message,
              needsAnswer: true,
            ),
          const FactRow(
            'Lock this phone too',
            'Your old phone stays signed in until you remove it in Settings.',
            icon: AppIcon.lock,
            needsAnswer: true,
          ),
        ],
      ),
    ],
  );
}
