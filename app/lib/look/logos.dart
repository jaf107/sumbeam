/// The banks and MFS whose logo we have. The pictures are in `logos/`, two for each name here.
enum Logo {
  bkash(r'\bbkash\b'),
  nagad(r'\bnagad\b'),
  brac(r'\bbrac\b'),
  // Mutual Trust Bank and Trust Axiata Pay are other companies.
  trust(r'(?<!mutual )\btrust\b(?! axiata)'),
  ebl(r'\bebl\b|\beastern bank\b'),
  // Many banks have a branch or a card with "city" in its name.
  city(r'^(the )?city\b|\bcity bank\b|\bcitytouch\b');

  const Logo(this._names);

  final String _names;

  String get picture => 'logos/$name.png';

  /// The same logo as one shape, to fill with a colour.
  String get shape => 'logos/${name}_shape.png';

  /// The logo that goes with an account's name. Null when we have none.
  static Logo? of(String account) =>
      values.where((logo) => RegExp(logo._names, caseSensitive: false).hasMatch(account)).firstOrNull;
}
