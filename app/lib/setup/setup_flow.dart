import 'package:flutter/widgets.dart';

import '../backup/open_backup_page.dart';
import '../backup/pick_backup.dart';
import '../inbox/guest_card.dart';
import '../lock/lock.dart';
import '../look/icons.dart';
import '../look/service_logo.dart';
import '../money/account.dart';
import '../money/changes.dart';
import '../money/money_store.dart';
import '../money/my_money.dart';
import '../money/source.dart';
import '../recovery/locked_key.dart';
import '../server/email_start.dart';
import '../server/server.dart';
import '../server/server_scope.dart';
import '../settings/settings.dart';
import '../shared/big_button.dart';
import '../shared/link_button.dart';
import '../shared/small_parts.dart';
import 'busy.dart';
import 'device_kind.dart';
import 'email_start_step.dart';
import 'setup_page.dart';
import 'setup_step.dart';
import 'sign_in_pages.dart';
import 'sms_setup.dart';
import 'which_accounts_page.dart';

/// Takes a new person from the first page to Home. It remembers which step is on the screen and which came before.
///
/// It asks only what can't wait: signing in and bank emails. The rest is on a list the person opens from
/// Home, see `finish_setup_page.dart`.
class SetupFlow extends StatefulWidget {
  const SetupFlow({
    super.key,
    required this.device,
    this.start = SetupStep.welcome,
    this.isBack = false,
    this.isReading = false,
    this.reason,
    this.emailStart = StartChoice.quarter,
    required this.onEmailStart,
    required this.onStep,
    required this.onGmailConnected,
    required this.onOtherAccount,
    required this.onDone,
  });

  final DeviceKind device;
  final SetupStep start;

  /// Someone who used Sumbeam before gets everything back, and skips most steps.
  final bool isBack;

  /// Whether the emails of someone who just connected Gmail are being read meanwhile.
  final bool isReading;

  /// Why the person has to sign in again, if they were signed out.
  final String? reason;

  /// How far back emails are read, and what remembers another choice.
  final StartChoice emailStart;
  final ValueChanged<StartChoice> onEmailStart;

  /// Called with each new step, so that the setup can go on after Sumbeam was closed.
  final void Function(SetupStep step, {required bool isBack}) onStep;

  /// Starts reading the emails. The person doesn't wait for it.
  final VoidCallback onGmailConnected;

  /// Signs out and forgets the person, who went back to use another account.
  final Future<void> Function() onOtherAccount;
  final VoidCallback onDone;

  @override
  State<SetupFlow> createState() => _SetupFlowState();
}

class _SetupFlowState extends State<SetupFlow> with Busy {
  late SetupStep _step = widget.start;

  /// Someone back from Google's page starts on a sign-in page, and can still go back to the first one.
  late final _before = <SetupStep>[if (_step == SetupStep.signIn && widget.reason == null) SetupStep.welcome];

  /// The address that was typed. After signing in it is the account that is open.
  late String _email = _addressIn(MoneyScope.read(context).now) ?? '';
  late StartChoice _emailStart = widget.emailStart;

  late bool _isBack = widget.isBack;
  late bool _gmailWorks = widget.isReading || MoneyScope.read(context).now.sourceOf(SourceKind.gmail).isWorking;

  /// What came right after signing in. Null until then.
  late SetupStep? _afterSignIn = switch (widget.start.index) {
    _ when widget.isBack => SetupStep.everythingIsBack,
    final index when index >= SetupStep.newHere.index => SetupStep.newHere,
    _ => null,
  };

  bool get _isSigningIn => _step == SetupStep.welcome || _step == SetupStep.signIn;

  Server get _server => ServerScope.of(context);
  bool get _isIphone => widget.device.isIphone;

  /// The Android app can't connect Gmail yet, so its setup starts with the accounts.
  SetupStep get _firstSetupStep => mayConnectGmail ? SetupStep.gmail : SetupStep.whichAccounts;

  static String? _addressIn(MyMoney money) =>
      money.settings.signIns[SignIn.email] ?? money.settings.signIns.values.firstOrNull;

  void _go(SetupStep step) {
    MoneyScope.read(context).clearNotice();
    setState(() {
      _before.add(_step);
      _step = step;
      problem = null;
    });
    widget.onStep(step, isBack: _isBack);
  }

  /// Everything that was answered stays, so going on again is quick.
  void _back() {
    final step = _before.isEmpty ? _stepBefore! : _before.removeLast();
    MoneyScope.read(context).clearNotice();
    setState(() {
      _step = step;
      problem = null;
    });
    widget.onStep(step, isBack: _isBack);
  }

  /// Where Back goes when Sumbeam was loaded again in between, as it is after Google's page.
  SetupStep? get _stepBefore => switch (_step) {
    SetupStep.welcome => null,
    SetupStep.signIn => widget.reason == null ? SetupStep.welcome : null,
    SetupStep.addToHomeScreen || SetupStep.typeEmail => SetupStep.welcome,
    // Signing in again goes through "Use another account".
    SetupStep.signedIn => null,
    SetupStep.typeCode => SetupStep.typeEmail,
    SetupStep.openBackup => SetupStep.welcome,
    SetupStep.newHere || SetupStep.everythingIsBack => SetupStep.signedIn,
    // A guest's setup starts here.
    SetupStep.gmail => _server.isGuest ? null : SetupStep.newHere,
    SetupStep.whichAccounts when !mayConnectGmail => _server.isGuest ? null : SetupStep.newHere,
    SetupStep.emailStart ||
    SetupStep.gmailRefused ||
    SetupStep.otherMailbox ||
    SetupStep.whichAccounts => SetupStep.gmail,
    SetupStep.sms => SetupStep.everythingIsBack,
  };

  VoidCallback? get _onBack => _before.isEmpty && _stepBefore == null ? null : _back;

  Future<void> _signedIn(SignedIn who) async {
    final money = await _server.loadMoney();
    if (!mounted) return;
    // Google tells the address, which nobody typed here.
    if (_isSigningIn) _email = _addressIn(money) ?? '';
    if (who.isNew) return _firstStep(SetupStep.newHere);
    // An account that exists opens Home. Anything still missing is on its setup list.
    final store = MoneyScope.read(context)..show(money);
    if (who.justConnected case final way?) store.say('${way.name} is now connected to this account');
    widget.onDone();
  }

  /// Straight into the setup, with nothing sent to our server. Gmail is the first step, as for someone new.
  void _startAsGuest() => ask(() async {
    await _server.startAsGuest();
    final money = await _server.loadMoney();
    if (!mounted) return;
    markGuestStart(LockScope.of(context).kept, money.today);
    MoneyScope.read(context).show(money);
    _go(_firstSetupStep);
    _before.clear();
  });

  /// The file the person picked on the first page, still locked.
  LockedKey? _backup;

  Future<void> _pickBackup() async {
    final backup = await pickBackup(MoneyScope.read(context));
    if (backup == null || !mounted) return;
    _backup = backup;
    _go(SetupStep.openBackup);
  }

  /// Everything is on this device now. When Sumbeam is closed here, it goes on with the first step that is left.
  void _broughtBack() {
    markGuestStart(LockScope.of(context).kept, MoneyScope.read(context).now.today);
    widget.onStep(_firstSetupStep, isBack: false);
  }

  void _firstStep(SetupStep step) {
    _afterSignIn = step;
    _go(step);
    // Going back must not ask to sign in again, because that is done.
    _before
      ..clear()
      ..add(SetupStep.signedIn);
  }

  /// Signs out first, so nothing of this account can get into the other.
  void _useOther() => ask(() async {
    await widget.onOtherAccount();
    if (!mounted) return;
    _afterSignIn = null;
    _isBack = false;
    _gmailWorks = false;
    _email = '';
    _emailStart = StartChoice.quarter;
    _go(SetupStep.welcome);
    _before.clear();
  });

  void _connectGmail() => ask(() async {
    final answer = await _server.connectGmail(start: _isBack ? null : _emailStart);
    if (!mounted) return;
    if (answer == GmailAnswer.refused) return _go(SetupStep.gmailRefused);
    _gmailWorks = true;
    if (!_isBack) {
      widget.onGmailConnected();
      return widget.onDone();
    }
    _afterEverythingIsBack();
  });

  /// SMS that already come in from the person's iPhone need nothing here, and a computer can't pass them on.
  bool get _needsSms =>
      widget.device != DeviceKind.computer && !MoneyScope.read(context).now.sourceOf(SourceKind.sms).isWorking;

  void _afterEverythingIsBack() => _needsSms ? _go(SetupStep.sms) : widget.onDone();

  void _smsArrived(Account account) {
    final store = MoneyScope.read(context);
    store.change(store.now.withSmsFrom(account));
    store.say('${account.name} is connected');
    widget.onDone();
  }

  void _smsLater() {
    final store = MoneyScope.read(context);
    store.change(store.now.withSource(SourceKind.sms, SourceState.notSetUp));
    widget.onDone();
  }

  String _startWords(DateTime today) {
    final day = startDay(_emailStart.from(today)!, today);
    return switch (_emailStart) {
      StartChoice.quarter => '$day, 90 days back',
      StartChoice.year => '$day, a year back',
      StartChoice.month || StartChoice.day => day,
    };
  }

  @override
  Widget build(BuildContext context) => PopScope(
    // Android's back button goes one step back, like the button on the page.
    canPop: _onBack == null,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _back();
    },
    // A new key for each step makes Flutter start every page fresh, with nothing typed.
    child: KeyedSubtree(key: ValueKey(_step), child: _page()),
  );

  Widget _page() {
    final money = MoneyScope.of(context).now;
    return switch (_step) {
      SetupStep.welcome || SetupStep.signIn => SignInChoicePage(
        // A page of its own for each, so a problem on one doesn't show on the other.
        key: ValueKey(_step),
        isFirstPage: _step == SetupStep.welcome,
        onHomeScreen: _step == SetupStep.welcome && widget.device == DeviceKind.iphoneBrowser
            ? () => _go(SetupStep.addToHomeScreen)
            : null,
        // Only in the apps. A phone's browser is the web app.
        onGuest: _step == SetupStep.welcome && _server.mayStartAsGuest && widget.device != DeviceKind.iphoneBrowser
            ? _startAsGuest
            : null,
        onBackup: _step == SetupStep.welcome && _server.mayStartAsGuest && widget.device != DeviceKind.iphoneBrowser
            ? _pickBackup
            : null,
        reason: widget.reason,
        onBack: _onBack,
        onEmail: () => _go(SetupStep.typeEmail),
        onSignedIn: _signedIn,
      ),
      SetupStep.addToHomeScreen => SetupPage(
        onBack: _back,
        title: 'Add Sumbeam to your Home Screen',
        text: 'It then opens full screen like any other app. You can also do this later.',
        buttons: [BigButton('Carry on in this browser', isMain: false, onTap: _back)],
        // Safari, Chrome and other browsers all work, so none is named.
        children: const [
          ListCard(
            children: [
              FactRow(
                'Tap Share',
                'The square with an arrow pointing up. In some browsers it’s inside the ••• menu.',
                number: 1,
              ),
              FactRow('Choose Add to Home Screen', 'If it asks, leave Open as Web App switched on.', number: 2),
              FactRow(
                'Open Sumbeam from its new icon',
                'You sign in there. The icon and this browser don’t share a sign-in.',
                number: 3,
              ),
            ],
          ),
        ],
      ),
      SetupStep.typeEmail => TypeEmailPage(
        start: _email,
        onBack: _back,
        onSent: (email) {
          _email = email;
          _go(SetupStep.typeCode);
        },
      ),
      SetupStep.typeCode => TypeCodePage(email: _email, onBack: _back, onSignedIn: _signedIn),
      SetupStep.openBackup => OpenBackupPage(
        locked: _backup!,
        onBack: _back,
        onBroughtBack: _broughtBack,
        onDone: widget.onDone,
      ),
      SetupStep.signedIn => SetupPage(
        onBack: _onBack,
        icon: AppIcon.check,
        title: 'You’re signed in',
        text: _email.isEmpty ? 'Carry on where you were.' : 'As $_email. Carry on where you were.',
        problem: problem,
        mayFail: true,
        buttons: [
          BigButton('Continue', onTap: () => _go(_afterSignIn!)),
          BigButton('Use another account', isMain: false, onTap: isBusy ? null : _useOther),
        ],
      ),
      SetupStep.newHere => SetupPage(
        onBack: _back,
        problem: problem,
        icon: AppIcon.person,
        title: 'You’re new here',
        text: _email.isEmpty
            ? 'There’s no Sumbeam account for this sign-in yet. Setting one up takes about a minute.'
            : 'There’s no Sumbeam account for $_email yet. Setting one up takes about a minute.',
        buttons: [
          BigButton('Set up Sumbeam', onTap: () => _go(_firstSetupStep)),
          BigButton('Look around first', isMain: false, onTap: widget.onDone),
          LinkButton('Use another account', onTap: _useOther),
        ],
        children: [
          ListCard(
            children: [
              if (mayConnectGmail)
                const FactRow(
                  'Connect your Gmail',
                  'Your bank emails become entries by themselves',
                  logo: ServiceLogo.gmail,
                )
              else
                const FactRow('Add your accounts', 'Then paste a bank SMS for Sumbeam to read', icon: AppIcon.bank),
              const FactRow('The rest can wait', 'Home keeps a short list of what’s left', icon: AppIcon.list),
            ],
          ),
        ],
      ),
      SetupStep.everythingIsBack => EverythingIsBackPage(
        onBack: _back,
        accounts: money.accounts.length,
        gmailWorks: _gmailWorks,
        mayConnectGmail: mayConnectGmail,
        needsSms: _needsSms,
        problem: problem,
        onContinue: _gmailWorks || !mayConnectGmail ? _afterEverythingIsBack : _connectGmail,
        onLater: _afterEverythingIsBack,
      ),
      SetupStep.gmail when _gmailWorks => SetupPage(
        onBack: _onBack,
        icon: AppIcon.check,
        title: 'Gmail is connected',
        text: widget.isReading ? 'Sumbeam is reading your bank emails meanwhile.' : 'New bank emails become entries.',
        buttons: [BigButton('Continue', onTap: widget.onDone)],
      ),
      SetupStep.gmail => SetupPage(
        onBack: _onBack,
        problem: problem,
        title: 'Connect your email',
        text: 'Your banks already email you about most payments. Sumbeam turns those emails into entries.',
        buttons: [
          BigButton('Connect Gmail', onTap: _connectGmail),
          BigButton('My bank emails go somewhere else', isMain: false, onTap: () => _go(SetupStep.otherMailbox)),
          LinkButton('Not now', onTap: () => _go(SetupStep.whichAccounts)),
        ],
        children: [
          ListCard(
            children: [
              FactRow(
                'Only bank emails are saved',
                'It starts from ${_startWords(money.today)}. Everything else is skipped, login codes included.',
                icon: AppIcon.mail,
              ),
              const FactRow(
                'Email text is deleted after 90 days',
                'Until then it’s on our server in India. Your entry is kept.',
                icon: AppIcon.clock,
              ),
              const FactRow(
                'Google will ask for your whole Gmail',
                'It has no smaller permission. Sumbeam can’t send or delete anything, and you can disconnect any time.',
                logo: ServiceLogo.gmail,
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: LinkButton('Change the start date', onTap: () => _go(SetupStep.emailStart)),
          ),
        ],
      ),
      SetupStep.emailStart => EmailStartStep(
        today: money.today,
        chosen: _emailStart,
        onBack: _back,
        onUse: (start) {
          widget.onEmailStart(start);
          _emailStart = start;
          _back();
        },
      ),
      SetupStep.gmailRefused => SetupPage(
        onBack: _back,
        problem: problem,
        icon: AppIcon.mail,
        title: 'Gmail isn’t connected',
        text:
            'Sumbeam can’t see your bank emails without that permission. If the Google page had a tick box, it needs '
            'to be ticked.',
        buttons: [
          BigButton('Try again', onTap: _connectGmail),
          BigButton(
            'Carry on without email',
            isMain: false,
            onTap: _isBack ? _afterEverythingIsBack : () => _go(SetupStep.whichAccounts),
          ),
        ],
      ),
      SetupStep.otherMailbox => SetupPage(
        onBack: _back,
        problem: problem,
        title: 'Only Gmail works for now',
        text: 'There are two ways round it.',
        buttons: [
          BigButton('Connect a Gmail', onTap: _connectGmail),
          BigButton('Use SMS instead', isMain: false, onTap: () => _go(SetupStep.whichAccounts)),
        ],
        children: const [
          ListCard(
            children: [
              FactRow(
                'Forward them to a Gmail',
                'Set your other mailbox to forward bank emails, then connect that Gmail.',
                icon: AppIcon.swap,
              ),
              FactRow(
                'Use SMS instead',
                'You add your accounts yourself. Setting up SMS comes after.',
                icon: AppIcon.message,
              ),
            ],
          ),
        ],
      ),
      SetupStep.whichAccounts => WhichAccountsPage(onBack: _back, onContinue: widget.onDone),
      SetupStep.sms => SmsSetup(
        canPassSms: _isIphone,
        gmailWorks: _gmailWorks,
        onConnectGmail: _connectGmail,
        onBack: _back,
        onDone: _smsArrived,
        onLater: _smsLater,
      ),
    };
  }
}
