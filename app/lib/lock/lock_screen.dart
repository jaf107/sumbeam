import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../money/money_store.dart';
import '../money/taka.dart';
import '../server/server.dart';
import '../server/server_scope.dart';
import '../setup/setup_page.dart';
import '../shared/big_button.dart';
import '../shared/link_button.dart';
import '../shared/number_keys.dart';
import '../shared/room.dart';
import 'choose_passcode.dart';
import 'face_unlock.dart';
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

  /// While Face ID asks, a second ask would only fail.
  bool _isAskingFace = false;
  bool _cameBack = false;
  late final AppLifecycleListener _comesBack;

  @override
  void initState() {
    super.initState();
    // Once each time the lock shows, and each time Sumbeam comes back while locked. Never again after a cancel: Face
    // ID's own prompt also makes Sumbeam inactive for a moment, so only a return from hidden counts. It asks once
    // Sumbeam is in front again, since it is still inactive when it shows.
    _comesBack = AppLifecycleListener(
      onShow: () => _cameBack = true,
      onResume: () {
        if (!_cameBack) return;
        _cameBack = false;
        _askFace();
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _askFace());
  }

  @override
  void dispose() {
    _comesBack.dispose();
    super.dispose();
  }

  /// Only while Sumbeam is in front, so a face never opens it behind the person's back.
  Future<void> _askFace() async {
    final name = widget.lock.faceUnlock;
    final state = WidgetsBinding.instance.lifecycleState;
    if (name == null || _isAskingFace || (state != null && state != AppLifecycleState.resumed)) return;
    _isAskingFace = true;
    final answer = await widget.lock.openWithFace();
    _isAskingFace = false;
    // "Fingerprint" starts the sentence on Android.
    final named = name[0].toUpperCase() + name.substring(1);
    final problem = switch (answer) {
      FaceAnswer.lockedOut => '$named is off for now. Type your passcode.',
      FaceAnswer.changed => '$named changed, so it is off. Type your passcode.',
      _ => null,
    };
    if (problem != null && mounted) setState(() => _soFar = PasscodeSoFar(problem: problem));
  }

  Future<void> _onDigit(String digit) async {
    // While one passcode is being checked, more digits do nothing.
    if (_soFar.isFull) return;
    setState(() => _soFar = _soFar.plus(digit));
    if (!_soFar.isFull) return;
    final isGuest = ServerScope.of(context).isGuest;
    final triesLeft = await widget.lock.open(_soFar.typed, waitsInstead: isGuest);
    if (triesLeft == null) return;
    if (triesLeft <= 0 && !isGuest) return widget.onTooMany();
    if (!mounted) return;
    final tries = triesLeft == 1 ? 'One try' : '$triesLeft tries';
    final minutes = (widget.lock.wait.inSeconds / 60).ceil();
    setState(
      () => _soFar = PasscodeSoFar(
        problem: switch (isGuest) {
          true when minutes > 0 => 'That isn’t it. Try again in ${minutes == 1 ? 'a minute' : '$minutes minutes'}.',
          true => 'That isn’t it.',
          false => 'That isn’t it. $tries left before you sign in again.',
        },
      ),
    );
  }

  void _onErase() {
    if (!_soFar.isFull) setState(() => _soFar = _soFar.erased);
  }

  /// Saves what still waits first, so nothing typed without internet is lost. Without internet it stays locked.
  Future<void> _signOut() async {
    setState(() => _isLeaving = true);
    try {
      await ServerScope.of(context).signOut(evenIfUnsaved: ServerScope.of(context).isGuest);
      if (mounted) ServerScope.leave(context);
    } on ServerProblem catch (problem) {
      if (mounted) setState(() => _signOutProblem = problem.message);
    } finally {
      if (mounted) setState(() => _isLeaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isGuest = ServerScope.of(context).isGuest;
    if (_isAsking) {
      final count = MoneyScope.read(context).now.entries.length;
      return SetupPage(
        icon: AppIcon.lock,
        title: isGuest
            ? 'Delete everything on this ${RoomScope.deviceName(context)}?'
            : 'Sign out of this ${RoomScope.deviceName(context)}?',
        text: isGuest
            ? 'Your ${digits(count * 100)} ${count == 1 ? 'entry' : 'entries'}, accounts and Gmail connection. Nobody can bring them back.'
            : 'Your entries stay safe. Sign in again to see them.',
        problem: _signOutProblem,
        mayFail: true,
        buttons: [
          BigButton(
            isGuest ? 'Delete everything' : 'Sign out',
            isDestructive: isGuest,
            onTap: _isLeaving ? null : _signOut,
          ),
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
      text: 'Your money stays hidden until you unlock it.',
      problem: _soFar.problem,
      mayFail: true,
      hasNumberKeys: true,
      buttons: [
        NumberPad(onDigit: _onDigit, onErase: _onErase),
        if (widget.lock.faceUnlock case final name?) LinkButton('Use $name', icon: AppIcon.face, onTap: _askFace),
        LinkButton(
          ServerScope.of(context).isGuest ? 'Forgot it? Delete everything' : 'Forgot it? Sign out',
          onTap: () => setState(() => _isAsking = true),
        ),
      ],
      children: [PasscodeMarks(_soFar.typed.length)],
    ),
  );
}
