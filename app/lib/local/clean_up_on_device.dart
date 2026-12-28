import 'device_tables.dart';

/// What the server's daily `private.clean_up` does: the text of a message goes after 90 days, and an entry the person
/// deleted over 30 days ago is erased. Its messages stay as empty marks, so they are never read again.
void cleanUpOnDevice(DeviceTables tables) {
  final now = tables.now();
  bool isOlder(Object? written, int days) =>
      written != null && DateTime.parse(written as String).isBefore(now.subtract(Duration(days: days)));

  for (final m in tables['messages']) {
    if (m['body'] != null && isOlder(m['received_at'], 90)) m['body'] = null;
  }

  final gone = {
    for (final c in tables['corrections'])
      if (isOlder(c['deleted_at'], 30)) c['entry_id'],
  };
  if (gone.isEmpty) return;
  final keys = [
    for (final e in tables['entries'])
      if (gone.contains(e['id'])) '${e['key']}',
  ];
  tables.delete('questions', (q) => keys.any((key) => '${q['key']}'.contains(key) || '${q['detail']}'.contains(key)));
  final messages = {
    for (final l in tables['entry_messages'])
      if (gone.contains(l['entry_id'])) l['message_id'],
  };
  tables.delete('readings', (r) => messages.contains(r['message_id']));
  tables.delete('balances', (b) => messages.contains(b['message_id']));
  for (final m in tables['messages'].where((m) => messages.contains(m['id']))) {
    m
      ..['body'] = null
      ..['sender'] = ''
      ..['erased_at'] = tables.nowText();
  }
  tables.delete('entries', (e) => gone.contains(e['id']));
}
