import 'package:flutter/widgets.dart';

import '../server/server.dart';

/// For a page with a button that asks the server something. Mix it into the page's State.
///
/// While the answer is on its way the button does nothing, and a problem is kept in [problem] to be shown.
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
    }
    if (mounted) setState(() => _isBusy = false);
  }
}
