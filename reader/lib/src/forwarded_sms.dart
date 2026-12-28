/// Finds an SMS that the person's own iPhone Shortcut sent on as an email. docs/technical-plan.md has the setup.
library;

import 'email.dart';

/// The subject the Shortcut puts on each email.
const forwardedSmsSubject = 'Sumbeam SMS';

/// How long Apple Mail may keep an email back while the phone has no internet. An older `At:` isn't believed.
const _longestDelay = Duration(days: 7);

/// The SMS inside [message], or null when [message] is any other email. [sentAt] is when Gmail got the email.
///
/// The email looks like this:
/// ```
/// From: bKash
/// At: 2026-12-28T10:53:00+06:00
/// Message: the SMS as it came
/// ```
/// Only the person's own account can give an email the SENT label, so nobody else can send one in.
///
/// `From:` and `At:` are read only above `Message:`, which is one of the first three lines. Everything after it is the
/// SMS, so an `At:` written inside an SMS can't change its time.
({String sender, DateTime receivedAt, String text})? forwardedSms(Map<String, Object?> message, DateTime sentAt) {
  final labels = message['labelIds'] as List<Object?>? ?? const [];
  if (!labels.contains('SENT')) return null;
  if (emailHeader(message, 'subject').trim().toLowerCase() != forwardedSmsSubject.toLowerCase()) return null;

  final lines = emailText(message).split('\n');
  final start = lines.take(3).toList().indexWhere((line) => line.startsWith('Message:'));
  if (start < 0) return null;
  final text = [lines[start].substring('Message:'.length), ...lines.skip(start + 1)].join('\n').trim();
  if (text.isEmpty) return null;
  String field(String name) =>
      lines.take(start).where((line) => line.startsWith('$name:')).firstOrNull?.substring(name.length + 1).trim() ?? '';
  final sender = field('From');
  final at = DateTime.tryParse(field('At').split(RegExp(r'\s')).first)?.toUtc();
  final isBelieved = at != null && !at.isAfter(sentAt) && sentAt.difference(at) <= _longestDelay;
  return (
    // Banks send under a name. A plain number may be a friend's, and it isn't needed.
    sender: RegExp(r'\p{L}', unicode: true).hasMatch(sender)
        ? cleanText(sender).substring(0, sender.length.clamp(0, 40))
        : '',
    receivedAt: isBelieved ? at : sentAt,
    text: text,
  );
}
