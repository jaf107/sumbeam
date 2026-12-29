import 'package:flutter/widgets.dart';

import '../server/server.dart';

/// For a page with a button that asks the server something. Mix it into the page's State.
///
/// While the answer is on its way the button does nothing, and a problem is kept in [problem] to be shown.
/// Shown for a problem that isn't the server's.
const somethingWentWrong = 'Something went wrong. Try again.';

mixin Busy<T extends StatefulWidget> on State<T> {
  bool _isBusy = false;
  String? problem;

  bool get isBusy => _isBusy;

  Future<void> ask(Future<void> Function() work) async {
    if (_isBusy) return;
    setState(() {
      _isBusy = true;
      problem = null;
    });
    try {
      await work();
    } on ServerProblem catch (error) {
      problem = error.message;
    } catch (_) {
      // Anything else, such as a fault on this device, must not leave the page waiting forever.
      problem = somethingWentWrong;
    }
    if (mounted) setState(() => _isBusy = false);
  }
}
