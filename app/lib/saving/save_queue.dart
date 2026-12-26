import 'dart:async';
import 'dart:collection';

import '../server/server.dart';
import '../server/server_calls.dart';

/// Sends changes to the server one after the other, in the order the person made them.
///
/// Without internet they wait here and are tried again. Sending something twice does no harm, so an answer that got
/// lost on the way is no problem.
class SaveQueue {
  SaveQueue({required this.onWaiting, required this.onSaved, required this.onRefused, this._pause = _shortest});

  static const _shortest = Duration(seconds: 5);
  static const _longest = Duration(minutes: 2);

  /// Nothing gets through. Called once, not for every try.
  final void Function() onWaiting;

  /// Everything got through after waiting.
  final void Function() onSaved;

  /// The server said no. What was still waiting is dropped, because it may build on the refused change.
  final void Function(ServerProblem) onRefused;

  final _jobs = Queue<Future<void> Function()>();
  Future<void>? _sending;
  Timer? _retry;
  Duration _pause;
  bool _isWaiting = false;

  bool get isEmpty => _jobs.isEmpty;

  void add(Future<void> Function() job) {
    _jobs.add(job);
    if (!_isWaiting) flush().ignore();
  }

  /// Sends everything now. It ends when all is saved, or throws why it isn't.
  Future<void> flush() => _sending ??= _sendAll().whenComplete(() => _sending = null);

  Future<void> _sendAll() async {
    _retry?.cancel();
    while (_jobs.isNotEmpty) {
      final job = _jobs.first;
      try {
        await job();
        // Signing out may have emptied the queue in the meantime.
        if (_jobs.isNotEmpty && identical(_jobs.first, job)) _jobs.removeFirst();
      } on ServerProblem catch (problem) {
        if (_jobs.isEmpty) rethrow;
        if (problem != ServerProblem.noInternet && !_isBusy(problem)) {
          forget();
          onRefused(problem);
          rethrow;
        }
        if (!_isWaiting) onWaiting();
        _isWaiting = true;
        _retry = Timer(_pause, () => flush().ignore());
        _pause = _pause * 2 > _longest ? _longest : _pause * 2;
        rethrow;
      }
    }
    if (_isWaiting) onSaved();
    _isWaiting = false;
    _pause = _shortest;
  }

  /// A server that is busy or being repaired will take it later.
  static bool _isBusy(ServerProblem problem) =>
      problem is ServerSaidNo && (problem.status == 429 || problem.status >= 500);

  void forget() {
    _jobs.clear();
    _retry?.cancel();
    _isWaiting = false;
    _pause = _shortest;
  }
}
