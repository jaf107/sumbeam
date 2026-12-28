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
    } else if (step.index >= SetupStep.newHere.index || step == SetupStep.welcome || step == SetupStep.signIn) {
      _kept.write(_name, step.name);
    }
  }

  /// The page to go on with for someone who is just back from Google's sign-in page.
  SetupStep get signInPage => _kept.read(_name) == SetupStep.signIn.name ? SetupStep.signIn : SetupStep.welcome;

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

  /// Whether someone who is signed in still has steps to go. Nothing is remembered once they are through.
  bool get isUnfinished => _kept.read(_name) != null;

  /// Where to go on, or null when nothing is left. [gmail] is Google's answer, if the person is just back from its page.
  ({SetupStep step, bool isBack})? resume(GmailAnswer? gmail) {
    final kept = _kept.read(_name);
    if (kept == null) return null;
    final step = SetupStep.values.where((s) => s.name == kept).firstOrNull;
    // Someone who used Sumbeam before, or who left while signing in. The page offers all that is missing.
    final isBeforeSigningIn = step != null && step.index < SetupStep.newHere.index;
    if (kept == _back || isBeforeSigningIn) return (step: SetupStep.everythingIsBack, isBack: true);
    if (gmail == GmailAnswer.refused) return (step: SetupStep.gmailRefused, isBack: false);
    // Without a step, it is one that an older Sumbeam had. What it asked is on the setup list now.
    if (gmail == GmailAnswer.allowed || step == null) return null;
    // The page for the start date only leads back to the one before.
    return (step: step == SetupStep.emailStart ? SetupStep.gmail : step, isBack: false);
  }
}
