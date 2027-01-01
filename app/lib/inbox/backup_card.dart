import 'package:flutter/widgets.dart';

import '../backup/backup_page.dart';
import '../backup/last_backup.dart';
import '../backup/save_backup.dart';
import '../lock/lock.dart';
import '../look/icons.dart';
import '../look/tone.dart';
import '../money/days.dart';
import '../money/my_money.dart';
import '../shared/open_page.dart';
import 'todo_card.dart';

/// 30 days after the last backup file, for someone who doesn't sync. Like the guest card, it doesn't count as waiting.
Widget? backupCard(BuildContext context, MyMoney money, {required bool isSyncing, required VoidCallback onAnswered}) {
  final kept = LockScope.of(context).kept;
  if (isSyncing || !backupIsOld(kept, money.today)) return null;
  return TodoCard(
    icon: AppIcon.lock,
    title: 'Save a new backup?',
    detail: 'The last one is from ${lastBackup(kept)!.longName}',
    openLabel: 'See more',
    onOpen: () => openPage(context, const BackupPage()),
    buttons: [
      TodoButton('Save', icon: AppIcon.download, tone: Tone.moved, onTap: () => openSaveBackup(context)),
      TodoButton(
        'Not now',
        icon: AppIcon.close,
        onTap: () {
          backupNotNow(kept, money.today);
          onAnswered();
        },
      ),
    ],
  );
}
