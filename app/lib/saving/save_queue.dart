import 'dart:async';
import 'dart:collection';

import '../server/server.dart';

/// Sends changes to the server one after the other, in the order the person made them. Sending something twice does
/// no harm, so an answer that got lost on the way is no problem.
class SaveQueue {
  SaveQueue({required this.onDone, required this.onRefused, required this.onNoInternet});

  static const _shortest = Duration(seconds: 5);
  static const _longest = Duration(minutes: 2);

  /// Everything is saved.
  final void Function() onDone;

  /// The server said no. What was still waiting is dropped, because it may build on the refused change.
  final void Function(ServerProblem) onRefused;

  /// Nothing gets through. When this answers true, someone else takes care of what waits. Otherwise it stays here and
  /// is tried again.
  final bool Function() onNoInternet;

  final _jobs = Queue<Future<void> Function()>();
  Future<void>? _sending;
  Timer? _retry;
  Duration _pause = _shortest;

  bool get isEmpty => _jobs.isEmpty;

  void add(Future<void> Function() job) {
    _jobs.add(job);
    flush().ignore();
  }

  /// Sends everything now. It ends when all is saved, or throws why it isn't.
  Future<void> flush() => _jobs.isEmpty ? Future.value() : _sending ??= _sendAll().whenComplete(() => _sending = null);

  Future<void> _sendAll() async {
    _retry?.cancel();
    while (_jobs.isNotEmpty) {
      final job = _jobs.first;
      try {
        await job();
      } on ServerProblem catch (problem) {
        // Signing out may have emptied the queue in the meantime.
        if (_jobs.isEmpty) rethrow;
        if (!problem.canTryLater) {
          forget();
          onRefused(problem);
        } else if (onNoInternet()) {
          forget();
        } else {
          _retry = Timer(_pause, () => flush().ignore());
          _pause = _pause * 2 > _longest ? _longest : _pause * 2;
        }
        rethrow;
      }
      if (_jobs.isEmpty) return;
      _jobs.removeFirst();
    }
    _pause = _shortest;
    onDone();
  }

  void forget() {
    _jobs.clear();
    _retry?.cancel();
    _pause = _shortest;
  }
}
