import 'dart:convert';

import '../money/days.dart';
import '../money/my_money.dart';
import '../recovery/locked_key.dart';

/// Everything a backup file brings back (P12), and what the page says about it before it does.
class Backup {
  const Backup({
    required this.day,
    required this.entries,
    required this.accounts,
    required this.from,
    required this.to,
    required this.contents,
  });

  /// [contents] is what `Server.backUp` gave.
  factory Backup.of(MyMoney money, Map<String, Object?> contents) {
    final days = [for (final entry in money.entries) entry.day]..sort();
    return Backup(
      day: money.today,
      entries: money.entries.length,
      accounts: money.accounts.length,
      from: days.firstOrNull,
      to: days.lastOrNull,
      contents: contents,
    );
  }

  factory Backup.fromJson(Map<String, Object?> json) => Backup(
    day: DateTime.parse(json['day']! as String),
    entries: json['entries']! as int,
    accounts: json['accounts']! as int,
    from: DateTime.tryParse(json['from'] as String? ?? ''),
    to: DateTime.tryParse(json['to'] as String? ?? ''),
    contents: json['contents']! as Map<String, Object?>,
  );

  final DateTime day;
  final int entries;
  final int accounts;

  /// The days of the first and the last entry. Null without entries.
  final DateTime? from;
  final DateTime? to;
  final Map<String, Object?> contents;

  String get fileName => 'Sumbeam backup ${day.longName} ${day.year}.json';

  Map<String, Object?> toJson() => {
    'day': day.toIso8601String(),
    'entries': entries,
    'accounts': accounts,
    'from': from?.toIso8601String(),
    'to': to?.toIso8601String(),
    'contents': contents,
  };
}

/// Goes up when a file changes so much that an older Sumbeam can't open it.
const _version = 1;

/// The text of the file. Only [password] opens it, and the file says nothing else: no name, day or count.
Future<String> lockBackup(Backup backup, String password, {int memory = passcodeMemory}) async {
  final locked = await lockKey(
    utf8.encode(jsonEncode(backup.toJson())),
    WayBack.passcode,
    utf8.encode(password),
    memory: memory,
  );
  return jsonEncode({'sumbeam backup': _version, ...locked.toJson()});
}

/// Reads a picked file, still locked.
LockedKey readBackupFile(String text) {
  try {
    // `saveFile` puts a mark at the start.
    final json = jsonDecode(text.replaceFirst('\uFEFF', '')) as Map<String, Object?>;
    if (json['sumbeam backup']! as int > _version) {
      throw const NotABackup('This file is from a newer Sumbeam. Update this one first.');
    }
    return LockedKey.fromJson(json);
  } on NotABackup {
    rethrow;
  } catch (_) {
    throw const NotABackup('That isn’t a Sumbeam backup file');
  }
}

/// Null when [password] is wrong.
Future<Backup?> openBackup(LockedKey locked, String password) async {
  final open = await openKey(locked, utf8.encode(password));
  return open == null ? null : Backup.fromJson(jsonDecode(utf8.decode(open)) as Map<String, Object?>);
}

/// The picked file can't be a backup. [message] is ready to show.
class NotABackup implements Exception {
  const NotABackup(this.message);

  final String message;
}
