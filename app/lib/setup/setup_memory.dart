import '../lock/kept_on_phone.dart';
import '../server/email_start.dart';
import '../server/server.dart';
import 'setup_step.dart';

/// Remembers how far the setup is. In the web app, connecting Gmail leaves Sumbeam and loads it again from the start.
class SetupMemory {
  const SetupMemory(this._kept);

  static const _name = 'setup-step';
  static const _back = 'back';
  static const _startName = 'email-start';
  static const _reading = 'first-emails';

  final KeptOnPhone _kept;

  /// Of the steps before signing in, only the page where the person chose Google matters. Otherwise all of that starts
  /// again anyway.
  void remember(SetupStep step, {required bool isBack}) {
    if (isBack) {
      _kept.write(_name, _back);
    } else if (step.index >= SetupStep.gmail.index || step == SetupStep.signUp || step == SetupStep.signIn) {
      _kept.write(_name, step.name);
    }
  }

  /// The page to go on with for someone who is just back from Google's sign-in page.
  SetupStep get signInPage => _kept.read(_name) == SetupStep.signIn.name ? SetupStep.signIn : SetupStep.signUp;

  void forget() => _kept
    ..remove(_name)
    ..remove(_startName);

  /// How far back emails should be read, also after Google said no and Sumbeam was loaded again.
  StartChoice get emailStart =>
      StartChoice.values.where((s) => s.name == _kept.read(_startName)).firstOrNull ?? StartChoice.quarter;
  set emailStart(StartChoice start) => _kept.write(_startName, start.name);

  /// From connecting Gmail until all emails are read. Sumbeam may be closed in between.
  bool get isReadingFirstEmails => _kept.read(_reading) != null;
  void readingStarted() => _kept.write(_reading, 'yes');
  void readingDone() => _kept.remove(_reading);

  /// Where to go on. [gmail] is Google's answer, if the person is just back from its page.
  ({SetupStep step, bool isBack}) resume(GmailAnswer? gmail) {
    final kept = _kept.read(_name);
    final step = SetupStep.values.where((s) => s.name == kept).firstOrNull;
    // Someone who used Sumbeam before, or whose browser forgot the step. The page offers all that is missing.
    final isBeforeSigningIn = step != null && step.index < SetupStep.gmail.index;
    if (kept == null || kept == _back || isBeforeSigningIn) return (step: SetupStep.everythingIsBack, isBack: true);
    final next = switch ((gmail, step)) {
      (GmailAnswer.allowed, _) => SetupStep.lock,
      (GmailAnswer.refused, _) => SetupStep.gmailRefused,
      // A step that an older Sumbeam had. What it asked is on the setup list now.
      (_, null) => SetupStep.lock,
      // This page only leads back to the one before.
      (_, SetupStep.emailStart) => SetupStep.gmail,
      // The passcode is chosen in one go.
      (_, SetupStep.choosePasscode) => SetupStep.lock,
      (_, final step?) => step,
    };
    return (step: next, isBack: false);
  }
}
