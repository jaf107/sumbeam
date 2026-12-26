import '../lock/kept_on_phone.dart';
import '../server/server.dart';
import 'setup_step.dart';

/// Remembers how far the setup is. In the web app, connecting Gmail leaves Sumbeam and loads it again from the start.
class SetupMemory {
  const SetupMemory(this._kept);

  static const _name = 'setup-step';
  static const _back = 'back';
  static const _reading = 'first-emails';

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

  /// From connecting Gmail until all emails are read. Sumbeam may be closed in between.
  bool get isReadingFirstEmails => _kept.read(_reading) != null;
  void readingStarted() => _kept.write(_reading, 'yes');
  void readingDone() => _kept.remove(_reading);

  /// Where to go on. [gmail] is Google's answer, if the person is just back from its page.
  ({SetupStep step, bool isBack}) resume(GmailAnswer? gmail) {
    final kept = _kept.read(_name);
    final step = SetupStep.values.where((s) => s.name == kept).firstOrNull;
    // Someone who used Sumbeam before, or whose browser forgot the step. The page offers all that is missing.
    if (kept == null || kept == _back) return (step: SetupStep.everythingIsBack, isBack: true);
    final next = switch ((gmail, step)) {
      (GmailAnswer.allowed, _) => SetupStep.lock,
      (GmailAnswer.refused, _) => SetupStep.gmailRefused,
      // A step that an older Sumbeam had. What it asked is on the setup list now.
      (_, null) => SetupStep.lock,
      // The passcode is chosen in one go.
      (_, SetupStep.choosePasscode) => SetupStep.lock,
      (_, final step?) => step,
    };
    return (step: next, isBack: false);
  }
}
