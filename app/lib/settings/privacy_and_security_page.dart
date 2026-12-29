import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../kept/move_here_page.dart';
import '../lock/choose_passcode.dart';
import '../local/on_device.dart';
import '../lock/lock.dart';
import '../look/icons.dart';
import '../money/money_store.dart';
import '../recovery/way_back_row.dart';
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
            if (onDevice) const WayBackRow(),
            // Only for trying the page until the move is built.
            if (onDevice && kDebugMode)
              ListRow(
                icon: AppIcon.phone,
                name: 'Moving your money here',
                detail: 'A try with invented numbers. Moves nothing.',
                hasArrow: true,
                onTap: () => openMoveDemo(context),
              ),
          ],
        ),
        // Both rows are always there, so turning the lock on or off moves nothing, even when scrolled to the end.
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
          ],
        ),
      ],
    );
  }
}
