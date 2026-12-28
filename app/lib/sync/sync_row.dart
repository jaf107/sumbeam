import 'package:flutter/widgets.dart';

import '../lock/lock.dart';
import '../look/icons.dart';
import '../money/money_store.dart';
import '../money/taka.dart';
import '../recovery/way_back_row.dart';
import '../server/server.dart';
import '../server/server_scope.dart';
import '../shared/choice_sheet.dart';
import '../shared/switch_row.dart';

/// "Sync across devices", in Privacy and security (P16 to P18). Off at first.
class SyncRow extends StatefulWidget {
  const SyncRow({super.key});

  @override
  State<SyncRow> createState() => _SyncRowState();
}

class _SyncRowState extends State<SyncRow> {
  var _isOn = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final isOn = await ServerScope.of(context).isSyncing();
      if (mounted) setState(() => _isOn = isOn);
    });
  }

  /// Asks once. The first time, the person also picks a way back in, so a lost device doesn't lose the data.
  void _turnOn() {
    final count = MoneyScope.read(context).now.entries.length;
    showQuestion(
      context,
      // `digits` groups whole taka, so a count goes in as poisha: 1240 is written 1,240.
      title: 'Sync your ${digits(count * 100)} ${count == 1 ? 'entry' : 'entries'}?',
      text: 'They are locked before they leave. Only your devices can open them.',
      firstIsMain: true,
      answers: [
        (
          'Sync',
          () {
            if (wayBackIn(LockScope.of(context).kept) != null) {
              _change(on: true);
            } else {
              openWayBack(context, onLocked: () => _change(on: true));
            }
          },
        ),
        ('Not now', () {}),
      ],
    );
  }

  Future<void> _change({required bool on}) async {
    final (store, server) = (MoneyScope.read(context), ServerScope.of(context));
    setState(() => _isOn = on);
    try {
      await server.syncAcrossDevices(on: on);
      store.say(on ? 'Your devices sync from now on' : 'This device no longer syncs');
    } on ServerProblem catch (problem) {
      // Without internet, it is on all the same, and sends everything once it can.
      if (!problem.canTryLater) {
        if (mounted) setState(() => _isOn = !on);
        await server.syncAcrossDevices(on: !on).catchError((_) {});
      }
      store.say(problem.message);
    }
  }

  @override
  Widget build(BuildContext context) => SwitchRow(
    icon: AppIcon.cloud,
    name: 'Sync across devices',
    detail: 'Locked, so only your devices can read it',
    isOn: _isOn,
    onChange: (on) => on ? _turnOn() : _change(on: false),
  );
}
