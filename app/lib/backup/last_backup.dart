import '../lock/kept_on_phone.dart';
import '../money/days.dart';

const _savedName = 'backup-saved', _askedName = 'backup-asked';

/// The day the last backup file was saved on this device. Null before the first.
DateTime? lastBackup(KeptOnPhone kept) => DateTime.tryParse(kept.read(_savedName) ?? '');

void markBackup(KeptOnPhone kept, DateTime today) => kept
  ..write(_savedName, today.toIso8601String())
  ..remove(_askedName);

/// "Not now" in the Inbox. It asks again after as many days.
void backupNotNow(KeptOnPhone kept, DateTime today) => kept.write(_askedName, today.toIso8601String());

/// For the next person on this device.
void forgetBackups(KeptOnPhone kept) => kept
  ..remove(_savedName)
  ..remove(_askedName);

/// Whether the last backup is so old that the Inbox asks for a new one. It never asks for a first one.
bool backupIsOld(KeptOnPhone kept, DateTime today) {
  final last = DateTime.tryParse(kept.read(_askedName) ?? '') ?? lastBackup(kept);
  return last != null && !today.isBefore(last.plusDays(30));
}
