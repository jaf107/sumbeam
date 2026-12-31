/// Shop names that are only close, such as two branches or one letter apart. The Inbox asks once whether they are one
/// shop, and the answer is kept (C31, C23). Names that are the same after the place comes off join in `_joinPlaces`.
library;

import 'match.dart';
import 'types.dart';

const _shopKinds = {Kind.spend, Kind.refund};
const _prefix = 'same_shop:';

/// A place or a store number at the end of a name, as in "SAMPLE CAFE GULSHAN" and "SAMPLE CAFE 12".
final placeAtEnd = RegExp(r'\s+(\p{L}{3,}|#?\d{1,5})$', unicode: true);

/// Whether a word names what a shop is, or is one cut short, as "PHARM" is "PHARMACY".
bool isBusinessWord(String word) => _businessWords.any((w) => w.startsWith(word.toLowerCase()));

/// Gives the names of each "Same shop" answer the name kept. [answers] are by question key: the kept name, or null for
/// "Different shops". Gives the names that must never join without a question.
Set<String> applyShopAnswers(List<Entry> entries, Map<String, String?> answers) {
  final kept = <String, String>{};
  final apart = <String>{};
  for (final MapEntry(:key, :value) in answers.entries) {
    final names = key.substring(_prefix.length).split('|');
    if (value == null) {
      apart.addAll(names);
    } else {
      for (final name in names) {
        if (name != value.toUpperCase()) kept[name] = value;
      }
    }
  }
  // A later answer can join a kept name again.
  String follow(String name) {
    final seen = <String>{};
    for (
      var next = kept[name.toUpperCase()];
      next != null && seen.add(name.toUpperCase());
      next = kept[name.toUpperCase()]
    ) {
      name = next;
    }
    return name;
  }

  for (final e in entries) {
    if (_shopKinds.contains(e.kind) && e.party != null) e.party = follow(e.party!);
  }
  return apart;
}

/// One question for each group of close names not answered yet. Never when the person gave them different categories.
/// [categories] are the person's, by the shop's name in capitals.
// ponytail: compares every two names, fine for a few thousand shops.
List<Map<String, Object?>> sameShopQuestions(
  List<Entry> entries,
  Map<String, String> categories,
  Set<String> answered,
) {
  final shops = <String, _Shop>{};
  for (final e in entries) {
    if (!_shopKinds.contains(e.kind) || e.party == null) continue;
    shops.putIfAbsent(e.party!.toUpperCase(), () => _Shop(e.party!, e.at)).add(e.at);
  }
  final branches = <String, List<_Shop>>{};
  for (final shop in shops.values) {
    if (shop.base case final base?) (branches[base.toUpperCase()] ??= []).add(shop);
  }
  final groups = <({List<_Shop> shops, String kept, String? base})>[
    for (final MapEntry(key: base, value: group) in branches.entries)
      if (group.length > 1)
        (shops: group, kept: (group..sort((a, b) => a.first.compareTo(b.first))).first.base!, base: base),
  ];
  // Two branches one letter apart are already asked about with their branches.
  final all = shops.values.toList();
  for (final (i, a) in all.indexed) {
    for (final b in all.skip(i + 1)) {
      final isBranches = a.base != null && a.base?.toUpperCase() == b.base?.toUpperCase();
      if (!isBranches && _oneLetterApart(a.name, b.name)) {
        groups.add((shops: [a, b], kept: _keptOf(a, b, categories), base: null));
      }
    }
  }
  return [
    for (final group in groups)
      if (!answered.contains(_key(group.shops)) && !_hasTwoCategories(group.shops, group.base, categories))
        {
          'key': _key(group.shops),
          'type': 'same_shop',
          'detail': {
            'names': [
              for (final shop in [...group.shops]..sort((a, b) => b.payments.compareTo(a.payments)))
                {'name': shop.name, 'payments': shop.payments, 'last': shop.last.toIso8601String()},
            ],
            'keep': group.kept,
          },
        },
  ];
}

/// The shared part of branches counts too, because they would join it.
bool _hasTwoCategories(List<_Shop> shops, String? base, Map<String, String> categories) {
  final names = [for (final s in shops) s.name.toUpperCase(), ?base];
  return {for (final name in names) ?categories[name]}.length > 1;
}

String _key(List<_Shop> group) => '$_prefix${([for (final s in group) s.name.toUpperCase()]..sort()).join('|')}';

/// The name with a category, else the one with more payments, else the one seen first.
String _keptOf(_Shop a, _Shop b, Map<String, String> categories) {
  final (hasA, hasB) = (categories.containsKey(a.name.toUpperCase()), categories.containsKey(b.name.toUpperCase()));
  if (hasA != hasB) return hasA ? a.name : b.name;
  if (a.payments != b.payments) return a.payments > b.payments ? a.name : b.name;
  return a.first.isAfter(b.first) ? b.name : a.name;
}

/// The same name but for one word of 5 letters or more, with one letter added, left out, changed or two swapped.
/// A digit is never a typo, and a business word never counts.
bool _oneLetterApart(String a, String b) {
  final (x, y) = (a.toUpperCase().split(RegExp(r'\s+')), b.toUpperCase().split(RegExp(r'\s+')));
  if (x.length != y.length) return false;
  final differ = [
    for (var i = 0; i < x.length; i++)
      if (x[i] != y[i]) i,
  ];
  if (differ.length != 1) return false;
  final (u, v) = (x[differ.single], y[differ.single]);
  bool isWord(String w) => w.length >= 5 && !w.contains(RegExp(r'\d')) && !isBusinessWord(w);
  return isWord(u) && isWord(v) && _oneEdit(u, v);
}

bool _oneEdit(String a, String b) {
  if (a.length < b.length) return _oneEdit(b, a);
  if (a.length - b.length > 1) return false;
  var i = 0;
  while (i < b.length && a[i] == b[i]) {
    i++;
  }
  if (a.length > b.length) return a.substring(i + 1) == b.substring(i);
  if (i == a.length) return false;
  if (a.substring(i + 1) == b.substring(i + 1)) return true;
  return i + 1 < a.length && a[i] == b[i + 1] && a[i + 1] == b[i] && a.substring(i + 2) == b.substring(i + 2);
}

class _Shop {
  _Shop(this.name, this.first) : last = first;

  final String name;
  DateTime first;
  DateTime last;
  int payments = 0;

  /// The name before a place or a number at its end. Null when there is none.
  late final String? base = () {
    final word = placeAtEnd.firstMatch(name)?[1];
    return word == null || isBusinessWord(word) ? null : name.substring(0, name.length - word.length).trimRight();
  }();

  void add(DateTime at) {
    payments++;
    if (at.isBefore(first)) first = at;
    if (at.isAfter(last)) last = at;
  }
}

/// Words that name what a shop is, not where. "SAMPLE MART PHARMACY" is another shop than "SAMPLE MART".
const _businessWords = {
  'store', 'stores', 'shop', 'shopping', 'mart', 'supershop', 'super', 'market', 'mall', 'bazar', 'bazaar', //
  'pharmacy', 'pharma', 'dairy', 'food', 'foods', 'kabab', 'kebab', 'cafe', 'coffee', 'tea', 'restaurant', 'kitchen',
  'grill', 'bakery', 'bakers', 'sweets', 'pizza', 'burger', 'chicken', 'juice', 'grocery', 'express', 'plus', 'online',
  'ltd', 'limited', 'plc', 'enterprise', 'traders', 'house', 'center', 'centre', 'corner', 'hotel', 'fashion',
  'electronics', 'telecom', 'hospital', 'clinic', 'diagnostic', 'lab', 'salon', 'parlour', 'gym', 'books', 'outlet',
};
