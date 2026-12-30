/// Turns an email into the plain text the reader expects, and hides long numbers before anything is saved.
library;

import 'dart:convert';

import 'names.dart';

const _entities = {
  'nbsp': ' ',
  'amp': '&',
  'lt': '<',
  'gt': '>',
  'quot': '"',
  'apos': "'",
  'bull': '•',
  'copy': '©',
  'mdash': '—',
  'ndash': '–',
};

RegExp _anyCase(String pattern) => RegExp(pattern, caseSensitive: false);

/// No transaction alert comes close to this length. Reading more would let one huge email hold up everyone's check.
const longestMessage = 10000;

/// Halves of a character pair and the zero character, which the database refuses.
final _broken = RegExp(r'\p{Cs}|\x00', unicode: true);

/// The start of a text, without characters that can't be saved.
String cleanText(String text) =>
    (text.length > longestMessage ? text.substring(0, longestMessage) : text).replaceAll(_broken, ' ');

String _decodeEntities(String text) => text.replaceAllMapped(_anyCase(r'&(?:#(\d+)|#x([0-9a-f]+)|([a-z]+));'), (m) {
  final name = m[3];
  if (name != null) return _entities[name.toLowerCase()] ?? m[0]!;
  final code = m[1] != null ? int.tryParse(m[1]!) : int.tryParse(m[2]!, radix: 16);
  return code != null && code > 0 && code <= 0x10ffff ? String.fromCharCode(code) : ' ';
});

/// A line break that came from a table row and must survive its parent cell.
const _row = '\u0001';

final _tag = RegExp('<[^<>]+>');
// Innermost tables first, because emails use tables inside tables for layout.
final _innermostTable = _anyCase(r'<table\b(?:(?!<table\b)[\s\S])*?<\/table\s*>');

/// Removes everything from each [open] to the [close] after it.
String _without(String text, Pattern open, Pattern close) {
  final kept = StringBuffer();
  var at = 0;
  while (true) {
    final start = text.indexOf(open, at);
    final end = start < 0 ? null : close.allMatches(text, start).firstOrNull?.end;
    if (end == null) return (kept..write(text.substring(at))).toString();
    kept.write('${text.substring(at, start)} ');
    at = end;
  }
}

String htmlToText(String html) {
  var text = _without(html, '<!--', '-->');
  for (final name in ['style', 'script', 'head', 'title']) {
    text = _without(text, _anyCase('<$name\\b'), _anyCase('</$name\\s*>'));
  }
  text = text.replaceAll(RegExp(r'\s+'), ' ');

  while (_innermostTable.hasMatch(text)) {
    text = text.replaceAllMapped(_innermostTable, (m) => _tableToText(m[0]!));
  }
  text = text.replaceAll(_anyCase(r'<br\s*\/?>|<\/(?:p|div|tr|h\d|li)>'), '\n').replaceAll(_tag, '');
  return _decodeEntities(text)
      .replaceAll(_row, '\n')
      .split('\n')
      .map((line) => line.replaceAll(RegExp(r'[^\S\n]+'), ' ').trim())
      .where((line) => line.isNotEmpty)
      .join('\n');
}

String _tableToText(String table) {
  final rows = <String>[];
  for (final row in table.split(_anyCase(r'<tr\b[^>]*>')).skip(1)) {
    final cells = row
        .split(_anyCase(r'<t[dh]\b[^>]*>'))
        .skip(1)
        .map(_cellText)
        .where((cell) => cell.replaceAll('&nbsp;', '').trim().isNotEmpty)
        .toList();
    if (cells.isEmpty) continue;
    if (cells.length < 2 || cells.any((cell) => cell.contains(_row))) {
      rows.add(cells.join('\n'));
    } else {
      rows.add('| ${cells.map((c) => c.replaceAll(RegExp(r'\s+'), ' ').replaceAll('|', '/')).join(' | ')} |');
    }
  }
  return '$_row${rows.join(_row)}$_row';
}

String _cellText(String cell) =>
    cell.replaceAll(_anyCase(r'<br\s*\/?>|<\/(?:p|div)>'), '\n').replaceAll(_tag, '').trim();

/// Finds the first part of a Gmail message with this type, however deeply it is nested.
String? _findPart(Map<String, Object?> part, String type) {
  final data = (part['body'] as Map<String, Object?>?)?['data'] as String?;
  if (part['mimeType'] == type && data != null && data.isNotEmpty) {
    return utf8.decode(base64.decode(base64.normalize(data)), allowMalformed: true);
  }
  for (final child in part['parts'] as List<Object?>? ?? const []) {
    final hit = _findPart(child! as Map<String, Object?>, type);
    if (hit != null && hit.isNotEmpty) return hit;
  }
  return null;
}

final _statementWords = RegExp(r'statement|\bbill\b', caseSensitive: false);

/// Gmail's id for the PDF of a card statement in this message: the first PDF attached to an email whose subject or
/// words say "statement" or "bill" (CC18). Null when there is none.
String? statementPdf(Map<String, Object?> message, String text) {
  if (!_statementWords.hasMatch('${emailHeader(message, 'subject')}\n$text')) return null;
  String? find(Map<String, Object?> part) {
    final id = (part['body'] as Map<String, Object?>?)?['attachmentId'] as String?;
    final name = (part['filename'] as String? ?? '').toLowerCase();
    if (id != null && (name.endsWith('.pdf') || part['mimeType'] == 'application/pdf')) return id;
    for (final child in part['parts'] as List<Object?>? ?? const []) {
      if (find(child! as Map<String, Object?>) case final id?) return id;
    }
    return null;
  }

  return find(message['payload']! as Map<String, Object?>);
}

/// The readable text of a message, given as the JSON that Gmail returns.
String emailText(Map<String, Object?> message) {
  final payload = message['payload']! as Map<String, Object?>;
  final html = _findPart(payload, 'text/html');
  return cleanText(html != null && html.isNotEmpty ? htmlToText(html) : _findPart(payload, 'text/plain') ?? '');
}

String emailSender(Map<String, Object?> message) {
  final from = emailHeader(message, 'from');
  return (RegExp(r'<([^<>]+)>\s*$').firstMatch(from)?[1] ?? from).trim().toLowerCase().replaceAll(_broken, ' ');
}

/// The name the sender writes under. Empty when there is only an address.
String emailSenderName(Map<String, Object?> message) {
  final name = RegExp(r'^(.*)<[^<>]+>\s*$').firstMatch(emailHeader(message, 'from'))?[1] ?? '';
  return bankName(cleanText(name).replaceAll('"', '').trim());
}

/// The value of the header with this [name], written in small letters. Empty when there is none.
String emailHeader(Map<String, Object?> message, String name) {
  final payload = message['payload']! as Map<String, Object?>;
  for (final header in (payload['headers'] as List<Object?>? ?? const []).cast<Map<String, Object?>>()) {
    if ((header['name']! as String).toLowerCase() == name) {
      return header['value']! as String;
    }
  }
  return '';
}

/// Digits in one run or joined by dashes, or a card number written in groups with spaces.
final _longNumber = RegExp(r'(?<![A-Za-z0-9*])(?:\d{4} \d{4} \d{4} \d{4}|\d{4} \d{6} \d{5}|\d[\d-]{8,}\d)(?![\d*])');

/// Keeps the last four digits of card, account and phone numbers. Dates and amounts are shorter, so they stay.
String maskLongNumbers(String text) => text.replaceAllMapped(_longNumber, (m) {
  final digits = m[0]!.replaceAll(RegExp('[- ]'), '');
  if (digits.length < 10) return m[0]!;
  return '*' * (digits.length - 4) + digits.substring(digits.length - 4);
});
