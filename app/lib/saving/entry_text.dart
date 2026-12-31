import '../money/entry.dart';

/// Writes an entry down for this phone, and reads it again. Only entries that the server doesn't have yet need this.
extension EntryText on Entry {
  Map<String, Object?> toKept() => {
    'id': id,
    'kind': kind.name,
    'day': day.toIso8601String(),
    'name': name,
    'category': category,
    'amount': wholeAmount,
    'paidBack': paidBack,
    'account': account,
    'toAccount': toAccount,
    'note': note,
    'wasExpected': wasExpected,
    'interest': interest?.name,
    'fee': fee?.name,
    'labels': labels,
    'loan': loan?.name,
    'parts': [
      for (final p in parts) {'category': p.category, 'amount': p.amount, 'goesWith': p.goesWith},
    ],
  };

  static Entry fromKept(Map<String, Object?> kept) => Entry(
    id: kept['id']! as String,
    kind: EntryKind.values.byName(kept['kind']! as String),
    day: DateTime.parse(kept['day']! as String),
    name: kept['name']! as String,
    category: kept['category']! as String,
    amount: kept['amount']! as int,
    paidBack: kept['paidBack']! as int,
    account: kept['account']! as String,
    toAccount: kept['toAccount'] as String?,
    note: kept['note']! as String,
    wasExpected: kept['wasExpected']! as bool,
    interest: Interest.values.asNameMap()[kept['interest']],
    fee: Fee.values.asNameMap()[kept['fee']],
    labels: [...?(kept['labels'] as List?)?.cast<String>()],
    loan: Loan.values.asNameMap()[kept['loan']],
    parts: [
      for (final p in [...?(kept['parts'] as List?)?.cast<Map<String, Object?>>()])
        Part(p['category']! as String, p['amount']! as int, goesWith: p['goesWith'] as String?),
    ],
  );
}
