import 'package:flutter/widgets.dart';

import '../loading/rows.dart';
import '../look/icons.dart';
import '../money/days.dart';
import '../money/money_store.dart';
import '../server/server.dart';
import '../server/server_scope.dart';
import '../shared/small_parts.dart';

/// When Gmail was last checked, and a way to check now. What came of it is a notice, so the row stays one short line
/// and nothing moves.
class CheckNowRow extends StatefulWidget {
  const CheckNowRow({super.key});

  @override
  State<CheckNowRow> createState() => _CheckNowRowState();
}

class _CheckNowRowState extends State<CheckNowRow> {
  DateTime? _checkedAt;
  bool _isUnfinished = false;
  bool _isChecking = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Again after every change to the money, because new emails change that.
    MoneyScope.of(context);
    _load();
  }

  Future<void> _load() async {
    try {
      final start = await ServerScope.of(context).emailStart();
      if (!mounted || start == null) return;
      setState(() {
        _checkedAt = start.checkedAt;
        _isUnfinished = start.isUnfinished;
      });
    } on ServerProblem {
      // Without internet, what was there stays.
    }
  }

  Future<void> _check() async {
    final (server, store) = (ServerScope.of(context), MoneyScope.read(context));
    final before = store.now.entries.length;
    setState(() => _isChecking = true);
    await server.catchUp();
    await _load();
    if (!mounted) return;
    setState(() => _isChecking = false);
    store.say(switch (store.now.entries.length - before) {
      <= 0 => 'Nothing new in Gmail',
      1 => '1 new entry',
      final news => '$news new entries',
    });
  }

  String _words(DateTime today) {
    final at = _checkedAt;
    if (_isChecking) return 'Checking…';
    if (_isUnfinished) return 'Reading emails…';
    if (at == null) return 'Not yet';
    final day = dhakaDay(at) == today ? 'Today' : dhakaDay(at).longName;
    return '$day, ${dhakaClock(at) ?? '12:00 am'}';
  }

  @override
  Widget build(BuildContext context) => ListRow(
    icon: AppIcon.clock,
    name: 'Last checked',
    detail: _words(MoneyScope.of(context).now.today),
    amount: 'Check now',
    onTap: _isChecking ? null : _check,
  );
}
