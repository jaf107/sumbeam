import '../money/money_store.dart';
import '../recovery/locked_key.dart';
import 'backup_file.dart';
import 'pick_file.dart';

/// Gives the text of the file the person picks, or null when they pick none. Tests put another one here.
Future<String?> Function() pickFile = pickWithDevice;

/// Lets the person pick a backup file. When it isn't one, it says so and gives null.
Future<LockedKey?> pickBackup(MoneyStore store) async {
  // What was said about a file picked before.
  store.clearNotice();
  final String? text;
  try {
    text = await pickFile();
  } catch (_) {
    // Such as a photo, which isn't text.
    store.say('That isn’t a Sumbeam backup file');
    return null;
  }
  if (text == null) return null;
  try {
    return readBackupFile(text);
  } on NotABackup catch (no) {
    store.say(no.message);
    return null;
  }
}
