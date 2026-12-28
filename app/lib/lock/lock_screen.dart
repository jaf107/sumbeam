import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../server/server.dart';
import '../server/server_scope.dart';
import '../setup/setup_page.dart';
import '../shared/big_button.dart';
import '../shared/link_button.dart';
import '../shared/number_keys.dart';
import '../shared/room.dart';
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

  /// After "Forgot it?", the page asks before it signs out.
  bool _isAsking = false;
  bool _isLeaving = false;
  String? _signOutProblem;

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

  /// Saves what still waits first, so nothing typed without internet is lost. Without internet it stays locked.
  Future<void> _signOut() async {
    setState(() => _isLeaving = true);
    try {
      await ServerScope.of(context).signOut();
      if (mounted) ServerScope.leave(context);
    } on ServerProblem catch (problem) {
      if (mounted) setState(() => _signOutProblem = problem.message);
    } finally {
      if (mounted) setState(() => _isLeaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isAsking) {
      return SetupPage(
        icon: AppIcon.lock,
        title: 'Sign out of this ${RoomScope.deviceName(context)}?',
        text: 'Your entries stay safe. Sign in again to see them.',
        problem: _signOutProblem,
        mayFail: true,
        buttons: [
          BigButton('Sign out', onTap: _isLeaving ? null : _signOut),
          BigButton(
            'Keep trying',
            isMain: false,
            onTap: () => setState(() {
              _isAsking = false;
              _signOutProblem = null;
            }),
          ),
        ],
      );
    }
    return _keys();
  }

  Widget _keys() => ComputerKeys(
    onDigit: _onDigit,
    onErase: _onErase,
    child: SetupPage(
      icon: AppIcon.lock,
      title: 'Sumbeam is locked',
      text: 'Your money stays hidden until you type your passcode.',
      problem: _soFar.problem,
      mayFail: true,
      hasNumberKeys: true,
      buttons: [
        NumberPad(onDigit: _onDigit, onErase: _onErase),
        LinkButton('Forgot it? Sign out', onTap: () => setState(() => _isAsking = true)),
      ],
      children: [PasscodeMarks(_soFar.typed.length)],
    ),
  );
}
