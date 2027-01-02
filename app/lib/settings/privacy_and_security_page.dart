import 'package:flutter/widgets.dart';

import '../backup/backup_page.dart';
import '../kept/move_here.dart';
import '../lock/choose_passcode.dart';
import '../local/on_device.dart';
import '../lock/lock.dart';
import '../look/icons.dart';
import '../money/money_store.dart';
import '../recovery/way_back_row.dart';
import '../server/server_scope.dart';
import '../shared/detail_page.dart';
import '../shared/open_page.dart';
import '../shared/room.dart';
import '../shared/small_parts.dart';
import '../shared/switch_row.dart';
import '../sync/sync_row.dart';
import 'download_entries.dart';
import 'privacy_page.dart';

/// What protects the money data, and what the person can take with them.
class PrivacyAndSecurityPage extends StatelessWidget {
  const PrivacyAndSecurityPage({super.key});

  /// Six digits twice. The lock is only on once both match.
  void _choose(BuildContext context, {required bool isNew}) {
    final (lock, store) = (LockScope.of(context), MoneyScope.read(context));
    openFullPage(
      context,
      Builder(
        builder: (page) => ChoosePasscode(
          onBack: () => Navigator.of(page).pop(),
          onChosen: (passcode) async {
            await lock.choose(passcode);
            if (page.mounted) Navigator.of(page).pop();
            store.say(isNew ? 'Sumbeam asks for it from now on' : 'The passcode is changed');
          },
        ),
      ),
    );
  }

  /// Face ID only ever comes next to a passcode, and only after it worked once.
  Future<void> _turnFace(BuildContext context, String name, {required bool on}) async {
    final (lock, store) = (LockScope.of(context), MoneyScope.read(context));
    if (!on) {
      lock.turnFaceOff();
      return store.say('Sumbeam asks for the passcode only');
    }
    if (!lock.hasPasscode) return store.say('Turn on the passcode first');
    if (await lock.turnFaceOn()) store.say('Sumbeam opens with $name from now on');
  }

  @override
  Widget build(BuildContext context) {
    final lock = LockScope.of(context);
    return DetailPage(
      title: 'Privacy and security',
      children: [
        ListCard(
          children: [
            const CardHeading('Your data'),
            ListRow(
              icon: AppIcon.eye,
              name: 'What Sumbeam keeps',
              detail: 'And what it never sees',
              hasArrow: true,
              onTap: () => openPage(context, const PrivacyPage()),
            ),
            ListRow(
              icon: AppIcon.download,
              name: 'Download my entries',
              detail: 'A spreadsheet file',
              hasArrow: true,
              onTap: () => downloadEntries(context),
            ),
            if (onDevice) const BackupRow(),
            // A guest has no account to keep a way back in, or to move money from.
            if (onDevice && !ServerScope.of(context).isGuest) ...const [WayBackRow(), MoveHereRow()],
          ],
        ),
        // The rows are always there, so turning the lock or Face ID on or off moves nothing, even when scrolled to the
        // end. Face ID is there only where the device has it.
        ListCard(
          children: [
            CardHeading('This ${RoomScope.deviceName(context)}'),
            if (onDevice) const SyncRow(),
            SwitchRow(
              icon: AppIcon.lock,
              name: 'Ask for a passcode',
              detail: 'Each time Sumbeam opens',
              isOn: lock.hasPasscode,
              hasLine: false,
              onChange: (on) {
                if (on) return _choose(context, isNew: true);
                lock.forget();
                MoneyScope.read(context).say('Sumbeam opens without a passcode');
              },
            ),
            ListRow(
              icon: AppIcon.note,
              name: 'Change passcode',
              detail: '6 digits',
              hasArrow: lock.hasPasscode,
              onTap: lock.hasPasscode ? () => _choose(context, isNew: false) : null,
            ),
            if (lock.faceName case final name?)
              SwitchRow(
                icon: AppIcon.face,
                name: 'Unlock with $name',
                detail: 'Your passcode works too',
                isOn: lock.faceUnlock != null,
                onChange: (on) => _turnFace(context, name, on: on),
              ),
          ],
        ),
      ],
    );
  }
}
