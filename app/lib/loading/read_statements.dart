import '../money/statement.dart';
import 'rows.dart';

/// The statements that were opened, the newest first. A locked one shows as the card's locked bill instead.
List<CardStatement> readStatements(Tables tables, Map<String, String> names) {
  final locked = {
    for (final b in tables['card_bills'])
      if (b['came_by'] == 'locked_file') b['message_id'],
  };
  final toCheck = <Object?, int>{};
  for (final q in tables['questions']) {
    if (q.text('type').startsWith('statement_')) {
      final id = (q['detail']! as Row)['statement'];
      toCheck[id] = (toCheck[id] ?? 0) + 1;
    }
  }
  return [
    for (final s in tables['card_statements'])
      if (!locked.contains(s['message_id']) && names[s['card_id']] != null)
        CardStatement(
          id: s.text('id'),
          card: names[s['card_id']]!,
          billedOn: s.date('billed_on')!,
          lines: (s['lines'] as List? ?? const []).length,
          toCheck: toCheck[s['id']] ?? 0,
        ),
  ];
}
