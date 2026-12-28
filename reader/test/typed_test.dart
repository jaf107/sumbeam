import 'package:sumbeam_reader/sumbeam_reader.dart';
import 'package:test/test.dart';

ShownEntry entry(
  String id, {
  required String at,
  required String knownAt,
  String? from = 'bank',
  int taka = 50000,
  String? party,
}) => ShownEntry(
  id: id,
  kind: 'spend',
  from: from,
  taka: taka,
  at: DateTime.parse(at),
  knownAt: DateTime.parse(knownAt),
  party: party,
);

String same(String id) => id;

void main() {
  test('a typed entry joins the message about it that came later and is closest in time', () {
    final typed = entry('typed', at: '2026-12-08T06:00:00Z', knownAt: '2026-12-08T07:00:00Z', party: 'Sample Shop');
    final pairs = pairTyped(
      [typed],
      [
        entry('far', at: '2026-12-09T05:00:00Z', knownAt: '2026-12-09T05:00:00Z'),
        entry('near', at: '2026-12-08T06:30:00Z', knownAt: '2026-12-08T08:00:00Z'),
      ],
      same,
    );
    expect(pairs.single.read.id, 'near');
    expect(pairs.single.changed, ['party']);
  });

  test('a payment typed after its message came is a second payment', () {
    final typed = entry('typed', at: '2026-12-08T06:00:00Z', knownAt: '2026-12-08T09:00:00Z');
    final read = entry('read', at: '2026-12-08T06:00:00Z', knownAt: '2026-12-08T08:00:00Z');
    expect(pairTyped([typed], [read], same), isEmpty);
  });

  test('an entry typed on an account that was merged later still finds its message', () {
    final typed = entry('typed', at: '2026-12-08T06:00:00Z', knownAt: '2026-12-08T07:00:00Z', from: 'old');
    final read = entry('read', at: '2026-12-08T06:00:00Z', knownAt: '2026-12-08T08:00:00Z');
    expect(pairTyped([typed], [read], (id) => id == 'old' ? 'bank' : id), hasLength(1));
  });
}
