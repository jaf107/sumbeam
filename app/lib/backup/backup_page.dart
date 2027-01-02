import 'package:flutter/widgets.dart';

import '../lock/lock.dart';
import '../look/icons.dart';
import '../look/service_logo.dart';
import '../money/days.dart';
import '../money/money_store.dart';
import '../server/server_scope.dart';
import '../setup/setup_page.dart';
import '../shared/choice_sheet.dart';
import '../shared/detail_page.dart';
import '../shared/open_page.dart';
import '../shared/room.dart';
import '../shared/small_parts.dart';
import 'last_backup.dart';
import 'open_backup_page.dart';
import 'pick_backup.dart';
import 'save_backup.dart';

/// "Nothing saved yet", or the day of the last backup. It is drawn again after one is saved, because that gives a
/// notice.
String _savedWords(BuildContext context) {
  MoneyScope.of(context);
  final last = lastBackup(LockScope.of(context).kept);
  return last == null ? 'Nothing saved yet' : 'Saved on ${last.longName}';
}

/// "Backup file", in Privacy and security.
class BackupRow extends StatelessWidget {
  const BackupRow({super.key});

  @override
  Widget build(BuildContext context) => ListRow(
    icon: AppIcon.inbox,
    name: 'Backup file',
    detail: _savedWords(context),
    hasArrow: true,
    onTap: () => openPage(context, const BackupPage()),
  );
}

/// Saves a backup file, or opens one (P12).
class BackupPage extends StatelessWidget {
  const BackupPage({super.key});

  Future<void> _open(BuildContext context) async {
    final (server, store) = (ServerScope.of(context), MoneyScope.read(context));
    final device = RoomScope.deviceName(context);
    final isEmpty = await server.keepsNothing().catchError((_) => false);
    if (!context.mounted) return;
    if (!isEmpty) {
      return showQuestion(
        context,
        title: 'This $device already has entries',
        text: 'A backup opens only on a $device without any, so nothing you have is written over.',
        answers: [('OK', () {})],
      );
    }
    final locked = await pickBackup(store);
    if (locked == null || !context.mounted) return;
    openFullPage(
      context,
      Builder(
        builder: (page) {
          void close() => Navigator.of(page).pop();
          return OpenBackupPage(locked: locked, onBack: close, onBroughtBack: () {}, onDone: close);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) => DetailPage(
    title: 'Backup file',
    subtitle: 'All your money in one locked file, for when you lose this ${RoomScope.deviceName(context)}.',
    children: [
      ListCard(
        children: [
          ListRow(
            icon: AppIcon.download,
            name: 'Save a backup file',
            detail: _savedWords(context),
            hasLine: false,
            hasArrow: true,
            onTap: () => openSaveBackup(context),
          ),
          ListRow(
            icon: AppIcon.back,
            name: 'Open a backup file',
            detail: 'Brings everything back',
            hasArrow: true,
            onTap: () => _open(context),
          ),
        ],
      ),
      const ListCard(
        children: [FactRow('Gmail isn’t in it', 'You connect it again on a new phone', logo: ServiceLogo.gmail)],
      ),
    ],
  );
}
