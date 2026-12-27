import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../setup/setup_page.dart';
import '../shared/number_keys.dart';
import 'choose_passcode.dart';
import 'lock.dart';
import 'passcode_so_far.dart';

/// Covers everything until the right passcode is typed.
class LockScreen extends StatefulWidget {
  const LockScreen({super.key, required this.lock, required this.onTooMany});

  final Lock lock;

  /// After the last wrong try.
  final VoidCallback onTooMany;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  PasscodeSoFar _soFar = const PasscodeSoFar();

  Future<void> _onDigit(String digit) async {
    // While one passcode is being checked, more digits do nothing.
    if (_soFar.isFull) return;
    setState(() => _soFar = _soFar.plus(digit));
    if (!_soFar.isFull) return;
    final triesLeft = await widget.lock.open(_soFar.typed);
    if (triesLeft == null) return;
    if (triesLeft <= 0) return widget.onTooMany();
    if (!mounted) return;
    final tries = triesLeft == 1 ? 'One try' : '$triesLeft tries';
    setState(() => _soFar = PasscodeSoFar(problem: 'That isn’t it. $tries left before you sign in again.'));
  }

  void _onErase() {
    if (!_soFar.isFull) setState(() => _soFar = _soFar.erased);
  }

  @override
  Widget build(BuildContext context) => ComputerKeys(
    onDigit: _onDigit,
    onErase: _onErase,
    child: SetupPage(
      icon: AppIcon.lock,
      title: 'Sumbeam is locked',
      text: 'Your money stays hidden until you type your passcode.',
      problem: _soFar.problem,
      mayFail: true,
      hasNumberKeys: true,
      buttons: [NumberPad(onDigit: _onDigit, onErase: _onErase)],
      children: [PasscodeMarks(_soFar.typed.length)],
    ),
  );
}
