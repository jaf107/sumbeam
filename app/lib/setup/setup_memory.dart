import '../lock/kept_on_phone.dart';
import '../server/server.dart';
import 'setup_step.dart';

/// Remembers how far the setup is. In the web app, connecting Gmail leaves Sumbeam and loads it again from the start.
class SetupMemory {
  const SetupMemory(this._kept);

  static const _name = 'setup-step';
  static const _back = 'back';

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

  void forget() => _kept.remove(_name);

  /// Where to go on. [gmail] is Google's answer, if the person is just back from its page.
  ({SetupStep step, bool isBack}) resume(GmailAnswer? gmail) {
    final step = SetupStep.values.where((s) => s.name == _kept.read(_name)).firstOrNull;
    // Someone who used Sumbeam before, or whose browser forgot the step. The page offers all that is missing.
    if (step == null || step.index < SetupStep.gmail.index) return (step: SetupStep.everythingIsBack, isBack: true);
    final next = switch ((gmail, step)) {
      (GmailAnswer.allowed, _) => SetupStep.readingEmails,
      (GmailAnswer.refused, _) => SetupStep.gmailRefused,
      // These need something that was only on the page before.
      (_, SetupStep.smsWorks) => SetupStep.interest,
      (_, SetupStep.choosePasscode || SetupStep.ready) => SetupStep.lock,
      _ => step,
    };
    return (step: next, isBack: false);
  }
}
