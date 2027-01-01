import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/service_logo.dart';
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
import 'welcome_picture.dart';

/// Apple, Google or email. Only the ways that work today are shown.
///
/// The first page is one of these. It is the same for new and old accounts: the server says which it was.
class SignInChoicePage extends StatefulWidget {
  const SignInChoicePage({
    super.key,
    this.isFirstPage = false,
    this.onHomeScreen,
    this.onGuest,
    this.onBackup,
    this.reason,
    required this.onBack,
    required this.onEmail,
    required this.onSignedIn,
  });

  final bool isFirstPage;

  /// Shows how to add Sumbeam to the Home Screen. Only in a phone's browser.
  final VoidCallback? onHomeScreen;

  /// Starts without an account (P3). Only on the first page of the apps.
  final VoidCallback? onGuest;

  /// Brings everything back from a backup file, next to [onGuest].
  final VoidCallback? onBackup;

  /// Why the person has to sign in again, if they were signed out.
  final String? reason;
  final VoidCallback? onBack;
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
    await _go(await ServerScope.of(context).signInWith(way));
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
    final isFirst = widget.isFirstPage;
    return SetupPage(
      onBack: widget.onBack,
      icon: isFirst ? null : AppIcon.lock,
      picture: isFirst
          ? WelcomePicture(barsHeight: widget.onBackup == null || AboveButtons.isWide(context) ? 90 : 36)
          : null,
      title: isFirst
          ? 'Sumbeam'
          : widget.reason == null
          ? 'Welcome back'
          : 'Sign in to open Sumbeam',
      text: isFirst ? null : widget.reason ?? 'Use what you used last time.',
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
            child: BigButton('Continue with ${SignIn.google.name}', service: SignIn.google.logo, onTap: null),
          ),
        for (final (i, way) in others.indexed)
          BigButton(
            'Continue with ${way.name}',
            isMain: i == 0,
            service: way.logo,
            onTap: isBusy ? null : () => _signInWith(way),
          ),
        BigButton(
          isFirst ? 'Continue with email' : 'Sign in with email',
          isMain: others.isEmpty,
          onTap: isBusy ? null : widget.onEmail,
        ),
        if (widget.onHomeScreen case final onHomeScreen?)
          LinkButton('Add it to your Home Screen first', onTap: onHomeScreen),
        if (widget.onGuest case final onGuest?) LinkButton('Start without an account', onTap: onGuest),
        if (widget.onBackup case final onBackup?) LinkButton('Open a backup file', onTap: onBackup),
      ],
      children: [
        if (isFirst) ...[
          Text('See where your money goes without writing it down.', style: wordsStyle(context, WordSize.heading)),
          Paragraph(
            'Sumbeam reads the alerts your bank and bKash already send. It can never move your money.',
            color: Look.of(context).quietInk,
          ),
        ],
      ],
    );
  }
}

class TypeEmailPage extends StatefulWidget {
  const TypeEmailPage({
    super.key,
    this.start = '',
    this.forThisAccount = false,
    required this.onBack,
    required this.onSent,
  });

  final String start;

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
    ask(() async {
      await ServerScope.of(context).sendCode(email, forThisAccount: widget.forThisAccount);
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
    this.onSignedIn,
    this.deletes,
  });

  final String email;
  final bool forThisAccount;
  final VoidCallback onBack;
  final Future<void> Function(SignedIn who)? onSignedIn;

  /// For deleting the account (`settings/delete_page.dart`): the button deletes with the code, and "Keep my account"
  /// goes back.
  final Future<void> Function(String code)? deletes;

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
      if (widget.deletes case final deletes?) return deletes(code);
      final who = await ServerScope.of(context).checkCode(widget.email, code, forThisAccount: widget.forThisAccount);
      if (mounted) await widget.onSignedIn?.call(who);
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
      if (widget.deletes == null)
        BigButton('Continue', onTap: isBusy ? null : _check)
      else
        BigButton(
          isBusy ? 'Deleting everything…' : 'Delete everything',
          isDestructive: true,
          onTap: isBusy ? null : _check,
        ),
      LinkButton('Send it again', onTap: _sendAgain),
      if (widget.deletes != null) LinkButton('Keep my account', onTap: widget.onBack),
    ],
    children: [
      TextBox(
        controller: _typed,
        label: 'Code',
        hint: '6 digits',
        startsOpen: true,
        typing: digitsOnly,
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
    this.mayConnectGmail = true,
    required this.needsSms,
    this.problem,
    required this.onContinue,
    required this.onLater,
  });

  final VoidCallback onBack;
  final int accounts;
  final bool gmailWorks;

  /// False in the Android app, which can't connect Gmail yet. Then nothing asks for it.
  final bool mayConnectGmail;
  final bool needsSms;

  /// Why Gmail couldn't be connected again just now.
  final String? problem;
  final VoidCallback onContinue;

  /// Goes on without connecting Gmail again.
  final VoidCallback onLater;

  bool get _asksForGmail => !gmailWorks && mayConnectGmail;

  @override
  Widget build(BuildContext context) => SetupPage(
    onBack: onBack,
    title: 'Everything is back',
    text: 'Your accounts, entries and categories came with your account.',
    problem: problem,
    buttons: [
      BigButton(_asksForGmail ? 'Connect Gmail again' : 'Continue', onTap: onContinue),
      if (_asksForGmail) LinkButton('Not now', onTap: onLater),
    ],
    children: [
      ListCard(
        children: [
          FactRow(
            '$accounts ${accounts == 1 ? 'account' : 'accounts'} and all your entries',
            'Up to date as of today',
            icon: AppIcon.list,
          ),
          if (gmailWorks)
            const FactRow('Gmail is still connected', 'Nothing to do', logo: ServiceLogo.gmail)
          else if (!mayConnectGmail)
            const FactRow(
              'Gmail needs connecting again',
              'Reconnect it at sumbeam.app. New bank emails wait until then.',
              logo: ServiceLogo.gmail,
              needsAnswer: true,
            )
          else
            const FactRow(
              'Gmail needs connecting again',
              'Google ended the permission. New bank emails wait until you reconnect.',
              logo: ServiceLogo.gmail,
              needsAnswer: true,
            ),
          if (needsSms)
            const FactRow(
              'SMS needs setting up on this phone',
              'It can’t move from your old one.',
              icon: AppIcon.message,
              needsAnswer: true,
            ),
          const FactRow('Your other devices stay signed in', 'You can sign them out in Settings.', icon: AppIcon.phone),
        ],
      ),
    ],
  );
}
