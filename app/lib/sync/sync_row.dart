import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../lock/lock.dart';
import '../look/icons.dart';
import '../money/money_store.dart';
import '../money/taka.dart';
import '../recovery/way_back_row.dart';
import '../server/server.dart';
import '../local/device_calls.dart';
import '../server/server_scope.dart';
import '../shared/choice_sheet.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';
import '../settings/add_account_page.dart';
import '../shared/switch_row.dart';
import 'add_device.dart';
import 'new_device_page.dart';
import 'scan_page.dart';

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

  /// Asks once. The first time, the person also picks a way back in, so a lost device doesn't lose the data. A device
  /// of someone who syncs already is added by another device instead.
  Future<void> _turnOn() async {
    final needsAdding = await ServerScope.of(context).needsAdding().catchError((_) => false);
    if (!mounted) return;
    if (needsAdding) return _addThis();
    askToSync(context, onSync: () => _change(on: true));
  }

  Future<void> _change({required bool on}) async {
    final (store, server) = (MoneyScope.read(context), ServerScope.of(context));
    setState(() => _isOn = on);
    final kept = LockScope.of(context).kept;
    try {
      if (on) await sendWayBack(kept, server, starting: true);
      await server.syncAcrossDevices(on: on);
      store.say(on ? 'Your devices sync from now on' : 'This device no longer syncs');
    } on SyncNeedsKey {
      if (mounted) setState(() => _isOn = false);
      await server.syncAcrossDevices(on: false);
      _addThis();
    } on ServerProblem catch (problem) {
      // Without internet, it is on all the same, and sends everything once it can.
      if (!problem.canTryLater) {
        if (mounted) setState(() => _isOn = !on);
        await server.syncAcrossDevices(on: !on).catchError((_) {});
      }
      store.say(problem.message);
    }
  }

  void _addThis() => openNewDevicePage(
    context,
    onAdded: () {
      if (mounted) setState(() => _isOn = true);
    },
  );

  @override
  Widget build(BuildContext context) {
    // A guest's rows stay in their places, and open "Add an account".
    final isGuest = ServerScope.of(context).isGuest;
    return Column(
      children: [
        SwitchRow(
          icon: AppIcon.cloud,
          name: 'Sync across devices',
          detail: isGuest ? 'Needs an account' : 'Locked, so only your devices can read it',
          isOn: _isOn,
          onChange: (on) => isGuest
              ? openAddAccount(context)
              : on
              ? _turnOn()
              : _change(on: false),
        ),
        // Always there, so turning sync on moves nothing. The apps scan the QR code themselves; the web shows steps that
        // point to the app. A link that a phone's camera opens still works where the camera opens the web app (Android).
        ListRow(
          icon: AppIcon.plus,
          name: 'Add a device',
          detail: isGuest ? 'Needs an account' : 'With its QR code',
          hasArrow: _isOn,
          onTap: isGuest
              ? () => openAddAccount(context)
              : _isOn
              ? () {
                  if (!kIsWeb) return openScan(context);
                  markAddingDevice(LockScope.of(context).kept);
                  openFullPage(
                    context,
                    Builder(builder: (page) => AddDevicePage(onBack: () => Navigator.of(page).pop())),
                  );
                }
              : null,
        ),
      ],
    );
  }
}

/// Asks once. The first time, the person also picks a way back in, so a lost device doesn't lose the data.
void askToSync(BuildContext context, {required VoidCallback onSync}) {
  final count = MoneyScope.read(context).now.entries.length;
  showQuestion(
    context,
    // `digits` groups whole taka, so a count goes in as poisha: 1240 is written 1,240.
    title: 'Sync your ${digits(count * 100)} ${count == 1 ? 'entry' : 'entries'}?',
    text: 'They are locked before they leave. Only your devices can open them.',
    firstIsMain: true,
    answers: [
      ('Sync', () => wayBackIn(LockScope.of(context).kept) != null ? onSync() : openWayBack(context, onLocked: onSync)),
      ('Not now', () {}),
    ],
  );
}
