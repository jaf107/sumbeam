import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/backup/backup_file.dart';
import 'package:sumbeam/backup/last_backup.dart';
import 'package:sumbeam/lock/kept_on_phone.dart';
import 'package:sumbeam/made_up/december.dart';
import 'package:sumbeam/money/days.dart';

/// The locked file itself (P12). Everything here is invented.
void main() {
  final backup = Backup.of(december, const {
    'rows': {
      'shops': [
        {'name': 'খাবার ঘর'},
      ],
    },
  });

  test('only its password opens the file, and the file itself tells nothing', () async {
    final text = await lockBackup(backup, 'river tea 42', memory: 8);
    expect((jsonDecode(text) as Map).keys, {'sumbeam backup', 'way', 'salt', 'box', 'argon2id'});
    expect(text, isNot(contains('খাবার')));

    // `saveFile` puts a mark at the start.
    final locked = readBackupFile('\uFEFF$text');
    expect(await openBackup(locked, 'river tea 43'), isNull);
    final open = (await openBackup(locked, 'river tea 42'))!;
    expect(open.toJson(), backup.toJson());
    expect((open.entries, open.accounts), (december.entries.length, december.accounts.length));
    expect(open.fileName, 'Sumbeam backup 25 December 2026.json');
  });

  test('another file, a broken one and one from a newer Sumbeam say so', () async {
    Matcher says(String text) => throwsA(isA<NotABackup>().having((no) => no.message, 'message', contains(text)));
    for (final other in ['', 'hello', '[]', '{"a": 1}', '{"sumbeam backup": 1, "way": "passcode"}']) {
      expect(() => readBackupFile(other), says('isn’t a Sumbeam backup'), reason: other);
    }
    expect(() => readBackupFile('{"sumbeam backup": 2}'), says('newer Sumbeam'));
  });

  test('a new one is asked for 30 days after the last, again 30 days after Not now, and never for a first one', () {
    final kept = KeptWhileOpen();
    final saved = day(2026, 12, 2);
    expect(backupIsOld(kept, saved), isFalse);
    markBackup(kept, saved);
    expect(lastBackup(kept), saved);
    expect(backupIsOld(kept, day(2026, 12, 31)), isFalse);
    expect(backupIsOld(kept, day(2027, 1, 1)), isTrue);
    backupNotNow(kept, day(2027, 1, 1));
    expect(backupIsOld(kept, day(2027, 1, 30)), isFalse);
    expect(backupIsOld(kept, day(2027, 1, 31)), isTrue);
    markBackup(kept, day(2027, 1, 31));
    expect(backupIsOld(kept, day(2027, 2, 1)), isFalse);
  });
}
