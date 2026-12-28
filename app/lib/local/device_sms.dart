import 'package:sumbeam_reader/sumbeam_reader.dart';

import '../money/make_id.dart';
import 'device_calls.dart';
import 'device_gmail.dart';
import 'device_tables.dart';
import 'rebuild_on_device.dart';

const _longest = 4000; // a real alert is far shorter, even in Bangla

/// Reads an SMS the person pasted, as `/sms/paste` on the server. Gives the message's id, or null when it isn't about
/// a payment. Pasting is by hand, so the same text again is the same message.
String? pasteSms(DeviceTables tables, Object? whole) {
  if (whole is! String || whole.trim().isEmpty || whole.length > _longest) throw badRequest;
  final now = tables.now();
  final text = maskLongNumbers(cleanText(whole));
  final result = read(text, now);
  if (!isWorthSaving(text, result)) return null;
  final kept = partToKeep(text, result);
  final known = tables['messages'].where((m) => m['channel'] == 'sms' && m['body'] == kept).firstOrNull;
  if (known != null) return known['id']! as String;
  final id = saveMessage(
    tables,
    channel: 'sms',
    sender: '',
    externalId: 'pasted:${idFrom([kept])}',
    receivedAt: now,
    text: kept,
    result: result,
  );
  rebuildOnDevice(tables);
  return id;
}
