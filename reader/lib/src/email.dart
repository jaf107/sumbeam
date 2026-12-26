/// Turns an email into the plain text the reader expects, and hides long numbers before anything is saved.
library;

import 'dart:convert';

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

String _decodeEntities(String text) => text.replaceAllMapped(_anyCase(r'&(?:#(\d+)|#x([0-9a-f]+)|([a-z]+));'), (m) {
  final name = m[3];
  if (name != null) return _entities[name.toLowerCase()] ?? m[0]!;
  final code = m[1] != null ? int.tryParse(m[1]!) : int.tryParse(m[2]!, radix: 16);
  return code != null && code > 0 && code <= 0x10ffff ? String.fromCharCode(code) : ' ';
});

/// A line break that came from a table row and must survive its parent cell.
const _row = '\u0001';

final _tag = RegExp('<[^>]+>');
// Innermost tables first, because emails use tables inside tables for layout.
final _innermostTable = _anyCase(r'<table\b(?:(?!<table\b)[\s\S])*?<\/table\s*>');

String htmlToText(String html) {
  var text = html
      .replaceAll(RegExp(r'<!--[\s\S]*?-->'), ' ')
      .replaceAll(_anyCase(r'<(style|script|head|title)\b[\s\S]*?<\/\1\s*>'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ');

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

/// The readable text of a message, given as the JSON that Gmail returns.
String emailText(Map<String, Object?> message) {
  final payload = message['payload']! as Map<String, Object?>;
  final html = _findPart(payload, 'text/html');
  return html != null && html.isNotEmpty ? htmlToText(html) : _findPart(payload, 'text/plain') ?? '';
}

String emailSender(Map<String, Object?> message) {
  final payload = message['payload']! as Map<String, Object?>;
  var from = '';
  for (final header in (payload['headers'] as List<Object?>? ?? const []).cast<Map<String, Object?>>()) {
    if ((header['name']! as String).toLowerCase() == 'from') {
      from = header['value']! as String;
      break;
    }
  }
  return (RegExp(r'<([^<>]+)>\s*$').firstMatch(from)?[1] ?? from).trim().toLowerCase();
}

/// Keeps the last four digits of card, account and phone numbers. Dates and amounts are shorter, so they stay.
String maskLongNumbers(String text) => text.replaceAllMapped(RegExp(r'(?<![A-Za-z0-9*])\d[\d-]{8,}\d(?![\d*])'), (m) {
  final digits = m[0]!.replaceAll('-', '');
  if (digits.length < 10) return m[0]!;
  return '*' * (digits.length - 4) + digits.substring(digits.length - 4);
});
