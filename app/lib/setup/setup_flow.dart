import 'package:flutter/widgets.dart';

import '../lock/choose_passcode.dart';
import '../look/icons.dart';
import '../money/account.dart';
import '../money/changes.dart';
import '../money/money_store.dart';
import '../money/source.dart';
import '../money/taka.dart';
import '../server/server.dart';
import '../server/server_scope.dart';
import '../settings/settings.dart';
import '../shared/big_button.dart';
import '../shared/link_button.dart';
import '../shared/small_parts.dart';
import 'amounts_page.dart';
import 'busy.dart';
import 'device_kind.dart';
import 'interest_page.dart';
import 'reading_page.dart';
import 'ready_page.dart';
import 'setup_page.dart';
import 'setup_step.dart';
import 'sign_in_pages.dart';
import 'sms_setup.dart';
import 'welcome_page.dart';
import 'which_accounts_page.dart';

/// Takes a new person from the first page to Home. It remembers which step is on the screen and which came before.
///
/// Everything a person adds goes straight into the money store, so Home already has it at the end.
class SetupFlow extends StatefulWidget {
  const SetupFlow({
    super.key,
    required this.device,
    this.start = SetupStep.welcome,
    this.isBack = false,
    this.reason,
    required this.onStep,
    required this.onPasscode,
    required this.onDone,
  });

  final DeviceKind device;
  final SetupStep start;

  /// Someone who used Sumbeam before gets everything back, and skips most steps.
  final bool isBack;

  /// Why the person has to sign in again, if they were signed out.
  final String? reason;

  /// Called with each new step, so that the setup can go on after Sumbeam was closed.
  final void Function(SetupStep step, {required bool isBack}) onStep;

  /// Saves the passcode the person chose.
  final Future<void> Function(String passcode) onPasscode;
  final VoidCallback onDone;

  @override
  State<SetupFlow> createState() => _SetupFlowState();
}

class _SetupFlowState extends State<SetupFlow> with Busy {
  late SetupStep _step = widget.start;
  final _before = <SetupStep>[];

  String _email = '';

  late bool _isBack = widget.isBack;
  late bool _gmailWorks = widget.isBack && MoneyScope.read(context).now.sourceOf(SourceKind.gmail).isWorking;
  SignIn? _justConnected;
  String _smsAccount = '';

  Server get _server => ServerScope.of(context);
  bool get _isIphone => widget.device.isIphone;

  void _go(SetupStep step) {
    MoneyScope.read(context).clearNotice();
    setState(() {
      _before.add(_step);
      _step = step;
      problem = null;
    });
    widget.onStep(step, isBack: _isBack);
  }

  void _back() => setState(() {
    _step = _before.removeLast();
    problem = null;
  });

  Future<void> _signedIn(SignedIn who) async {
    final money = await _server.loadMoney();
    if (!mounted) return;
    if (who.isNew) return _go(_before.contains(SetupStep.signIn) ? SetupStep.noAccount : SetupStep.gmail);
    MoneyScope.read(context).show(money);
    _isBack = true;
    _gmailWorks = who.hasGmail;
    _justConnected = who.justConnected;
    _go(SetupStep.everythingIsBack);
  }

  void _connectGmail() => ask(() async {
    final answer = await _server.connectGmail();
    if (!mounted) return;
    if (answer == GmailAnswer.refused) return _go(SetupStep.gmailRefused);
    if (!_isBack) return _go(SetupStep.readingEmails);
    _gmailWorks = true;
    _afterEverythingIsBack();
  });

  /// SMS that already come in from the person's iPhone need nothing here, and a computer can't pass them on.
  bool get _needsSms =>
      widget.device != DeviceKind.computer && !MoneyScope.read(context).now.sourceOf(SourceKind.sms).isWorking;

  void _afterEverythingIsBack() => _go(_needsSms ? SetupStep.sms : SetupStep.lock);

  Future<void> _afterReading() async {
    await _emailsRead();
    if (mounted && problem != null) {
      final why = problem;
      _go(SetupStep.emailsStopped);
      setState(() => problem = why);
    }
  }

  void _readingStopped(Object why) {
    _go(SetupStep.emailsStopped);
    if (why is ServerProblem) setState(() => problem = why.message);
  }

  Future<void> _emailsRead() => ask(() async {
    final money = await _server.loadMoney(addFound: true);
    if (!mounted) return;
    MoneyScope.read(context).show(money);
    _go(money.accounts.any((a) => a.isFromMessages) ? SetupStep.whichAccounts : SetupStep.noBankEmails);
  });

  /// Merging accounts, or changing their kind, changes what the emails say is in them.
  void _toAmounts() => ask(() async {
    final store = MoneyScope.read(context);
    final isWaiting = store.now.accounts.any((a) => a.isFromMessages && (a.merged.isNotEmpty || a.amount == null));
    if (isWaiting) {
      final money = await _server.loadAgain(store.now);
      if (!mounted) return;
      store.show(money);
    }
    _go(SetupStep.amounts);
  });

  void _smsArrived(Account account) {
    final store = MoneyScope.read(context);
    store.change(store.now.withSmsFrom(account));
    _smsAccount = account.name;
    _go(SetupStep.smsWorks);
  }

  /// "Do this later" keeps a line on Home. "No" doesn't.
  void _withoutSms(SourceState state) {
    final store = MoneyScope.read(context);
    store.change(store.now.withSource(SourceKind.sms, state));
    _go(_isBack ? SetupStep.lock : SetupStep.interest);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    // Android's back button goes one step back, like the button on the page.
    canPop: _before.isEmpty,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _back();
    },
    // A new key for each step makes Flutter start every page fresh, with nothing typed.
    child: KeyedSubtree(key: ValueKey(_step), child: _page()),
  );

  Widget _page() {
    final money = MoneyScope.of(context).now;
    final wallet = money.accounts.where((a) => a.kind == AccountKind.mobileWallet).firstOrNull;
    void later() => _withoutSms(SourceState.notSetUp);
    return switch (_step) {
      SetupStep.welcome => WelcomePage(
        onStart: () => _go(widget.device == DeviceKind.iphoneBrowser ? SetupStep.addToHomeScreen : SetupStep.signUp),
        onSignIn: () => _go(SetupStep.signIn),
      ),
      SetupStep.addToHomeScreen => SetupPage(
        onBack: _back,
        title: 'Add Sumbeam to your Home Screen',
        text: 'It then opens full screen like any other app, and it can send you notifications.',
        buttons: [
          BigButton('I opened it from the icon', onTap: () => _go(SetupStep.signUp)),
          LinkButton('Carry on in Safari', onTap: () => _go(SetupStep.signUp)),
        ],
        children: const [
          ListCard(
            children: [
              FactRow('Tap Share in Safari', 'The square with an arrow pointing up.', number: 1),
              FactRow('Choose Add to Home Screen', 'Leave Open as Web App switched on.', number: 2),
              FactRow(
                'Open Sumbeam from its new icon',
                'You sign in there. Safari and the icon don’t share a sign-in, so do this first.',
                number: 3,
              ),
            ],
          ),
        ],
      ),
      SetupStep.signUp || SetupStep.signIn => SignInChoicePage(
        // A page of its own for each, so a problem on one doesn't show on the other.
        key: ValueKey(_step),
        isNew: _step == SetupStep.signUp,
        reason: widget.reason,
        onBack: _before.isEmpty ? null : _back,
        onEmail: () => _go(SetupStep.typeEmail),
        onSignedIn: _signedIn,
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
      SetupStep.noAccount => SetupPage(
        icon: AppIcon.search,
        title: 'We can’t find your account',
        text: 'There’s nothing under this one. You may have used Apple, Google or your email last time.',
        buttons: [
          BigButton('Try another sign-in', onTap: () => _go(SetupStep.signIn)),
          BigButton('Start a new account', isMain: false, onTap: () => _go(SetupStep.gmail)),
        ],
      ),
      SetupStep.everythingIsBack => EverythingIsBackPage(
        accounts: money.accounts.length,
        gmailWorks: _gmailWorks,
        needsSms: _needsSms,
        justConnected: _justConnected,
        problem: problem,
        onContinue: _gmailWorks ? _afterEverythingIsBack : _connectGmail,
        onLater: _afterEverythingIsBack,
      ),
      SetupStep.gmail => SetupPage(
        part: 1,
        problem: problem,
        title: 'Connect your email',
        text: 'Your banks already email you about most payments. Sumbeam turns those emails into entries.',
        buttons: [
          BigButton('Connect Gmail', onTap: _connectGmail),
          BigButton('My bank emails go somewhere else', isMain: false, onTap: () => _go(SetupStep.otherMailbox)),
          LinkButton('Not now', onTap: () => _go(SetupStep.whichAccounts)),
        ],
        children: const [
          ListCard(
            children: [
              FactRow(
                'Only bank emails are saved',
                'It starts with the last 90 days. Everything else is skipped, login codes included.',
                icon: AppIcon.mail,
              ),
              FactRow(
                'Email text is deleted after 90 days',
                'Until then it’s on our server in India. Your entry is kept.',
                icon: AppIcon.clock,
              ),
              FactRow(
                'Google will ask for your whole Gmail',
                'It has no smaller permission. Sumbeam can’t send or delete anything, and you can disconnect any time.',
                icon: AppIcon.help,
              ),
            ],
          ),
        ],
      ),
      SetupStep.gmailRefused => SetupPage(
        part: 1,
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
        part: 1,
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
                'You add your accounts yourself, and SMS alerts fill in the entries.',
                icon: AppIcon.message,
              ),
            ],
          ),
        ],
      ),
      SetupStep.readingEmails => ReadingPage(onDone: _afterReading, onStopped: _readingStopped),
      SetupStep.emailsStopped => SetupPage(
        part: 1,
        problem: problem,
        icon: AppIcon.mail,
        title: 'Reading stopped halfway',
        text: 'Sumbeam kept what it had already read. It carries on from there.',
        buttons: [
          BigButton('Try again', onTap: () => _go(SetupStep.readingEmails)),
          BigButton('Carry on with what it has', isMain: false, onTap: _emailsRead),
        ],
      ),
      SetupStep.noBankEmails => SetupPage(
        part: 1,
        problem: problem,
        icon: AppIcon.search,
        title: 'No bank emails in this Gmail',
        text:
            'Your bank may send them to another address, or only send SMS. Many banks can turn on email alerts if '
            'you ask.',
        buttons: [
          BigButton('Try another Gmail', onTap: _connectGmail),
          BigButton('Use SMS and add the rest myself', isMain: false, onTap: () => _go(SetupStep.whichAccounts)),
        ],
      ),
      SetupStep.whichAccounts => WhichAccountsPage(problem: problem, onContinue: _toAmounts),
      SetupStep.amounts => AmountsPage(onContinue: () => _go(SetupStep.bkash)),
      SetupStep.bkash => SetupPage(
        part: 3,
        icon: AppIcon.phone,
        title: wallet == null ? 'Do you use bKash?' : 'Let ${wallet.name} update itself?',
        text: widget.device == DeviceKind.computer
            ? 'It only sends SMS, so this part happens on your phone. Open Sumbeam there and carry on from here.'
            : wallet == null
            ? 'It only sends SMS, not email. Nagad, Rocket and banks that send only SMS work the same way.'
            : 'You added it a moment ago. Sumbeam can read its SMS, so you never have to type.',
        buttons: [
          if (widget.device == DeviceKind.computer)
            BigButton('Yes, I’ll finish it on my phone', onTap: later)
          else
            BigButton('Yes, set it up', onTap: () => _go(SetupStep.sms)),
          BigButton(wallet == null ? 'No' : 'Not now', isMain: false, onTap: () => _withoutSms(SourceState.turnedOff)),
        ],
      ),
      SetupStep.sms => SmsSetup(canPassSms: _isIphone, part: 3, onBack: _back, onDone: _smsArrived, onLater: later),
      SetupStep.smsWorks => SetupPage(
        part: 3,
        icon: AppIcon.check,
        title: '$_smsAccount is connected',
        text: _isIphone
            ? 'New SMS will reach Sumbeam by themselves from now on.'
            : 'Paste a new one under SMS in Settings whenever you like.',
        buttons: [BigButton('Continue', onTap: () => _go(_isBack ? SetupStep.lock : SetupStep.interest))],
        children: [
          if (money.accountCalled(_smsAccount) case final account?)
            ListCard(
              children: [
                ListRow(
                  icon: account.kind.icon,
                  name: account.name,
                  detail: 'From your latest SMS',
                  amount: account.amount == null ? '' : showTaka(account.amount!),
                  hasLine: false,
                ),
              ],
            ),
        ],
      ),
      SetupStep.interest => InterestPage(onDone: () => _go(SetupStep.lock)),
      SetupStep.lock => SetupPage(
        part: 4,
        icon: AppIcon.lock,
        title: 'Lock Sumbeam',
        text: 'Six digits open it each time. Face ID comes with the iPhone app.',
        buttons: [BigButton('Choose a passcode', onTap: () => _go(SetupStep.choosePasscode))],
      ),
      SetupStep.choosePasscode => ChoosePasscode(
        onBack: _back,
        onChosen: (passcode) async {
          await widget.onPasscode(passcode);
          if (!mounted) return;
          _isBack ? widget.onDone() : _go(SetupStep.ready);
        },
      ),
      SetupStep.ready => ReadyPage(onDone: widget.onDone),
    };
  }
}
