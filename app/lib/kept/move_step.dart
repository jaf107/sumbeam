/// How far the one-time move of the person's money onto this phone is (`docs/live-system.md`, step 4). The move code
/// sets it in a `ValueNotifier<MoveStep>`, and `move_here_page.dart` shows it.
sealed class MoveStep {
  const MoveStep();
}

/// The phone must be unlocked first.
class UnlockToMove extends MoveStep {
  const UnlockToMove();
}

/// Says what the move needs, before it starts.
class ReadyToMove extends MoveStep {
  const ReadyToMove();
}

enum MovePart { downloading, locking, checking }

/// Moving. [share] of the whole move is done, from 0 to 1.
class Moving extends MoveStep {
  const Moving(this.part, {required this.share, this.done = 0, this.total = 0, this.isPaused = false});

  final MovePart part;
  final double share;

  /// Messages downloaded, and how many there are.
  final int done;
  final int total;

  /// Sumbeam was closed or the phone locked. It goes on when Sumbeam opens.
  final bool isPaused;
}

/// It stopped, at [share]. The server still has everything.
class MoveStopped extends MoveStep {
  const MoveStopped(this.share);

  final double share;
}

class Moved extends MoveStep {
  const Moved({required this.entries, required this.accounts});

  final int entries;
  final int accounts;
}
