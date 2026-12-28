/// The banks and MFS whose logo we have. The pictures are in `logos/`, two for each name here.
enum Logo {
  bkash(r'\bbkash\b'),
  nagad(r'\bnagad\b'),
  brac(r'\bbrac\b'),
  // Mutual Trust Bank and Trust Axiata Pay are other companies.
  trust(r'(?<!mutual )\btrust\b(?! axiata)'),
  ebl(r'\bebl\b|\beastern bank\b'),
  // Many banks have a branch or a card with "city" in its name.
  city(r'^(the )?city\b|\bcity bank\b|\bcitytouch\b'),
  // Added for the list of names. New ones go at the end, because an account keeps the place of its colour.
  scb(r'\bstandard chartered\b|\bscb\b'),
  mtb(r'\bmutual trust\b|\bmtb\b'),
  agrani(r'\bagrani\b'),
  aibl(r'\bal-arafah\b|\baibl\b'),
  alfalah(r'\balfalah\b'),
  basic(r'\bbasic bank\b'),
  bcbl(r'\bbengal commercial\b|\bbcbl\b'),
  citi(r'\bcitibank\b|\bciti\b'),
  citizens(r'\bcitizens bank\b'),
  community(r'\bcommunity bank\b'),
  dbbl(r'\bdutch-bangla\b|\bdbbl\b'),
  exim(r'\bexport import bank\b|\bexim\b'),
  fsibl(r'\bfirst security\b|\bfsibl\b'),
  icb(r'\bicb islamic\b'),
  ific(r'\bific\b'),
  jamuna(r'\bjamuna bank\b'),
  mcash(r'\bmcash\b'),
  meghna(r'\bmeghna bank\b'),
  midland(r'\bmidland bank\b'),
  nrb(r'\bnrb bank\b'),
  nrbc(r'\bnrbc\b|\bnrb commercial\b'),
  okwallet(r'\bok wallet\b'),
  padma(r'\bpadma bank\b'),
  premier(r'\bpremier bank\b'),
  prime(r'\bprime bank\b'),
  probashi(r'\bprobashi\b'),
  pubali(r'\bpubali\b'),
  rakub(r'\brajshahi krishi\b|\brakub\b'),
  rupali(r'\brupali\b'),
  sonali(r'\bsonali\b'),
  southeast(r'\bsoutheast bank\b'),
  ucb(r'\bunited commercial bank\b|\bucb\b'),
  uttara(r'\buttara bank\b'),
  woori(r'\bwoori\b'),
  ab(r'\bab bank\b'),
  bankAsia(r'\bbank asia\b'),
  hsbc(r'\bhsbc\b'),
  modhumoti(r'\bmodhumoti\b'),
  nbl(r'\bnational bank\b|\bnbl\b'),
  sbac(r'\bsbac\b|\bsouth bangla agriculture\b'),
  union(r'\bunion bank\b'),
  ibbl(r'\bislami bank bangladesh\b|\bibbl\b'),
  bkb(r'\bbangladesh krishi\b|\bbkb\b'),
  ceylon(r'\bbank of ceylon\b|\bcombank\b'),
  dhaka(r'\bdhaka bank\b'),
  global(r'\bglobal islami\b'),
  hbl(r'\bhabib bank\b|\bhbl\b'),
  janata(r'\bjanata\b'),
  ncc(r'\bncc\b'),
  one(r'\bone bank\b'),
  sjibl(r'\bshahjalal\b|\bsjibl\b'),
  shimanto(r'\bshimanto\b'),
  sibl(r'\bsocial islami\b|\bsibl\b'),
  // Now called Standard Islami Bank. Not Standard Chartered, which comes first.
  standard(r'\bstandard (islami )?bank\b'),
  sbi(r'\bstate bank of india\b|\bsbi\b'),
  lankabangla(r'\blankabangla\b'),
  rocket(r'\brocket\b'),
  upay(r'\bupay\b'),
  tap(r'^tap\b|\btrust axiata\b');

  const Logo(this._names);

  final String _names;

  String get picture => 'logos/$name.png';

  /// The same logo as one shape, to fill with a colour.
  String get shape => 'logos/${name}_shape.png';

  /// The logo that goes with an account's name. Null when we have none.
  static Logo? of(String account) =>
      values.where((logo) => RegExp(logo._names, caseSensitive: false).hasMatch(account)).firstOrNull;
}
