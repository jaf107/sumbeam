/// Finds an SMS that the person's own iPhone Shortcut sent on as an email. docs/technical-plan.md has the setup.
library;

import 'email.dart';

/// The subject the Shortcut puts on each email.
const forwardedSmsSubject = 'Sumbeam SMS';

/// How long Apple Mail may keep an email back while the phone has no internet. An older `At:` isn't believed.
const _longestDelay = Duration(days: 7);

final _from = RegExp(r'^From:[^\S\n]*(.*)$', multiLine: true);
final _at = RegExp(r'^At:[^\S\n]*(\S+)', multiLine: true);
final _text = RegExp(r'^Message:[^\S\n]*([\s\S]*)$', multiLine: true);

/// The SMS inside [message], or null when [message] is any other email. [sentAt] is when Gmail got the email.
///
/// The email looks like this:
/// ```
/// From: bKash
/// At: 2026-12-28T10:53:00+06:00
/// Message: the SMS as it came
/// ```
/// Only the person's own account can give an email the SENT label, so nobody else can send one in.
({String sender, DateTime receivedAt, String text})? forwardedSms(Map<String, Object?> message, DateTime sentAt) {
  final labels = message['labelIds'] as List<Object?>? ?? const [];
  if (!labels.contains('SENT')) return null;
  if (emailHeader(message, 'subject').trim().toLowerCase() != forwardedSmsSubject.toLowerCase()) return null;

  final body = emailText(message);
  final text = _text.firstMatch(body)?[1]?.trim() ?? '';
  if (text.isEmpty) return null;
  final sender = _from.firstMatch(body)?[1]?.trim() ?? '';
  final at = DateTime.tryParse(_at.firstMatch(body)?[1] ?? '')?.toUtc();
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
