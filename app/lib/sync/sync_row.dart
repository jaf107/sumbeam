import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../lock/lock.dart';
import '../look/icons.dart';
import '../money/money_store.dart';
import '../money/taka.dart';
import '../recovery/way_back_row.dart';
import '../server/server.dart';
import '../backup/save_backup.dart';
import '../local/device_calls.dart';
import '../server/server_scope.dart';
import '../shared/big_button.dart';
import '../shared/choice_sheet.dart';
import '../shared/open_page.dart';
import '../shared/room.dart';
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

  var _isChanging = false;

  /// Looks when the page opens, and again when something is said, because another device may have turned sync off.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MoneyScope.of(context);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final isOn = await ServerScope.of(context).isSyncing();
      if (mounted && !_isChanging && isOn != _isOn) setState(() => _isOn = isOn);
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
    setState(() {
      _isOn = on;
      _isChanging = true;
    });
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
    } finally {
      _isChanging = false;
    }
  }

  /// On every device, or only on this one (P11). Either way, everything stays here.
  void _askToStop() {
    final device = RoomScope.deviceName(context);
    showSheet(
      context,
      title: 'Turn off sync?',
      text: 'This $device keeps everything.',
      content: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          ListCard(
            children: [
              ListRow(
                icon: AppIcon.trash,
                name: 'Stop on all devices',
                detail: 'Our server’s locked copy is deleted',
                isDestructive: true,
                hasLine: false,
                hasArrow: true,
                onTap: () {
                  Navigator.pop(sheet);
                  _askToDelete();
                },
              ),
              ListRow(
                icon: AppIcon.phone,
                name: 'Stop on this $device only',
                detail: 'Your other devices keep syncing',
                hasArrow: true,
                onTap: () {
                  Navigator.pop(sheet);
                  _change(on: false);
                },
              ),
            ],
          ),
          BigButton('Keep syncing', isMain: false, onTap: () => Navigator.pop(sheet)),
        ],
      ),
    );
  }

  void _askToDelete() {
    if (!mounted) return;
    showQuestion(
      context,
      title: 'Delete the locked copy?',
      text: 'It can’t be brought back. If you then lose your devices, only a backup file has your money.',
      destructive: 'Delete it',
      answers: [
        ('Delete it', _stopEverywhere),
        ('Save a backup file first', () => openSaveBackup(context)),
        ('Cancel', () {}),
      ],
    );
  }

  /// The switch stays on until our server has deleted its copy.
  Future<void> _stopEverywhere() async {
    final (store, server) = (MoneyScope.read(context), ServerScope.of(context));
    store.say('Deleting the locked copy…');
    try {
      await server.stopSyncEverywhere();
      if (mounted) setState(() => _isOn = false);
      store.say('Sync is off. The locked copy is deleted.');
    } on ServerProblem catch (problem) {
      store.say(
        problem.canTryLater
            ? 'Sync is still on. Connect to the internet and try again.'
            : 'Sync is still on. Try again in a moment.',
      );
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
              : _askToStop(),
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
