import '../lock/kept_on_phone.dart';
import '../server/server.dart';
import 'setup_step.dart';

/// Remembers how far the setup is. In the web app, connecting Gmail leaves Sumbeam and loads it again from the start.
class SetupMemory {
  const SetupMemory(this._kept);

  static const _name = 'setup-step';
  static const _back = 'back';

  final KeptOnPhone _kept;

  /// Only steps after signing in matter, because before that everything starts again anyway.
  void remember(SetupStep step, {required bool isBack}) {
    if (isBack) {
      _kept.write(_name, _back);
    } else if (step.index >= SetupStep.gmail.index) {
      _kept.write(_name, step.name);
    }
  }

  void forget() => _kept.remove(_name);

  /// Where to go on. [gmail] is Google's answer, if the person is just back from its page.
  ({SetupStep step, bool isBack}) resume(GmailAnswer? gmail) {
    final step = SetupStep.values.where((s) => s.name == _kept.read(_name)).firstOrNull;
    // Someone who used Sumbeam before, or whose browser forgot the step. The page offers all that is missing.
    if (step == null) return (step: SetupStep.everythingIsBack, isBack: true);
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
