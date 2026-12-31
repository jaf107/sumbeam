import 'package:flutter/widgets.dart';

import '../lock/lock.dart';
import '../look/icons.dart';
import '../money/money_store.dart';
import '../server/server.dart';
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

/// How much of the move is done when each part starts.
const _shares = {MovePart.downloading: 0.1, MovePart.locking: 0.6, MovePart.checking: 0.9};

/// Runs the move on its page. The unlock step shows only when the person asks for a passcode. [onDone] is called when
/// the page closes.
void openMoveHere(BuildContext context, {required VoidCallback onDone}) {
  final (lock, server, store) = (LockScope.of(context), ServerScope.of(context), MoneyScope.read(context));
  final step = ValueNotifier<MoveStep>(lock.hasPasscode ? const UnlockToMove() : const ReadyToMove());
  void unlocked() {
    if (!lock.isLocked && step.value is UnlockToMove) step.value = const ReadyToMove();
  }

  // Tapped Cancel: what arrives after is dropped, and nothing is kept.
  var isCancelled = false;
  var share = 0.0;
  Future<void> move() async {
    isCancelled = false;
    void show(MovePart part) {
      share = _shares[part]!;
      if (!isCancelled) step.value = Moving(part, share: share);
    }

    try {
      final moved = await server.moveHere(onPart: show, isCancelled: () => isCancelled);
      if (moved != null && !isCancelled) step.value = Moved(entries: moved.entries, accounts: moved.accounts);
    } on Object {
      // Nothing is kept when the move fails, and the server still has everything.
      if (!isCancelled) step.value = MoveStopped(share);
    }
  }

  lock.addListener(unlocked);
  openFullPage(
    context,
    Builder(
      builder: (page) {
        void close() {
          isCancelled = true;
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
          onOpen: () async {
            close();
            // Home still shows what was loaded before the money was here.
            try {
              store.show(await server.loadMoney());
            } on ServerProblem {
              // It shows the next time Sumbeam catches up.
            }
          },
        );
      },
    ),
  );
}
