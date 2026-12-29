import 'package:flutter/widgets.dart';

import '../lock/lock.dart';
import '../look/icons.dart';
import '../server/server_scope.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';
import 'move_here_page.dart';
import 'move_step.dart';

/// "Move your money here", in Privacy and security. It shows only while the move can start, so it goes after the move.
/// The app never offers the move by itself: Mahin starts it after the backup (decided on 29 December).
class MoveHereRow extends StatefulWidget {
  const MoveHereRow({super.key});

  @override
  State<MoveHereRow> createState() => _MoveHereRowState();
}

class _MoveHereRowState extends State<MoveHereRow> {
  var _canMove = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  Future<void> _check() async {
    if (!mounted) return;
    final canMove = await ServerScope.of(context).canMoveHere().catchError((_) => false);
    if (mounted) setState(() => _canMove = canMove);
  }

  @override
  Widget build(BuildContext context) => !_canMove
      ? const SizedBox.shrink()
      : ListRow(
          icon: AppIcon.phone,
          name: 'Move your money here',
          detail: 'Once, from our server to this phone',
          hasArrow: true,
          onTap: () => openMoveHere(context, onDone: _check),
        );
}

/// Runs the move on its page. The unlock step shows only when the person asks for a passcode. [onDone] is called when
/// the page closes.
void openMoveHere(BuildContext context, {required VoidCallback onDone}) {
  final (lock, server) = (LockScope.of(context), ServerScope.of(context));
  final step = ValueNotifier<MoveStep>(lock.hasPasscode ? const UnlockToMove() : const ReadyToMove());
  void unlocked() {
    if (!lock.isLocked && step.value is UnlockToMove) step.value = const ReadyToMove();
  }

  Future<void> move() async {
    // One request downloads everything, so the bar can't count messages (decided on 29 December).
    step.value = const Moving(MovePart.downloading, share: 0.3);
    try {
      final moved = await server.moveHere();
      step.value = Moved(entries: moved.entries, accounts: moved.accounts);
    } on Object {
      // Nothing is kept when the move fails, and the server still has everything.
      step.value = const MoveStopped(0.3);
    }
  }

  lock.addListener(unlocked);
  openFullPage(
    context,
    Builder(
      builder: (page) {
        void close() {
          lock.removeListener(unlocked);
          Navigator.of(page).pop();
          onDone();
        }

        return MoveHerePage(
          step: step,
          onUnlock: lock.close,
          onStart: move,
          onTryAgain: move,
          onStop: close,
          onOpen: close,
        );
      },
    ),
  );
}
