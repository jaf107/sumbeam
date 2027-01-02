/// Turns what a bank or card network writes into the name a person would use.
library;

RegExp _anyCase(String pattern) => RegExp(pattern, caseSensitive: false);

/// Cities that card networks put after a shop's name. Some are cut to five letters, as in "SINGA".
const _cities = [
  'Dhaka', 'Chattogram', 'Chittagong', 'Sylhet', 'Khulna', 'Rajshahi', 'Barishal', 'Rangpur', 'Mymensingh', //
  'Gazipur', 'Narayanganj', 'Cumilla', 'Bogura', 'Savar', "Cox's Bazar", 'Coxs Bazar',
  'Kolkata', 'Mumbai', 'Chennai', 'New Delhi', 'Bangalore', 'Bengaluru', 'Kathmandu', 'Colombo', 'Karachi', 'Lahore',
  'Makkah', 'Madinah', 'Jeddah', 'Riyadh', 'Dubai', 'Abu Dhabi', 'Sharjah', 'Doha', 'Kuwait City', 'Muscat',
  'Istanbul', 'Singapore', 'Kuala Lumpur', 'Bangkok', 'Jakarta', 'Hong Kong', 'Guangzhou', 'Tokyo', 'Seoul',
  'London', 'Dublin', 'Luxembourg', 'Amsterdam', 'Paris', 'Berlin', 'Stockholm', 'Toronto', 'New York',
  'San Francisco', 'Seattle', 'Los Gatos', 'Sydney', 'Melbourne',
];
const _cutTo = 5;

/// The rest of Bangladesh's 64 districts, as they are spelled on cards. Never cut short: "FARID" and "BHOLA" are also
/// people's names.
const _districts = [
  'Bagerhat', 'Bandarban', 'Barguna', 'Barisal', 'Bhola', 'Bogra', 'Brahmanbaria', 'Chandpur', 'Chapainawabganj', //
  'Chuadanga', 'Comilla', 'Dinajpur', 'Faridpur', 'Feni', 'Gaibandha', 'Gopalganj', 'Habiganj', 'Jamalpur', 'Jashore',
  'Jessore', 'Jhalokati', 'Jhalokathi', 'Jhenaidah', 'Joypurhat', 'Khagrachhari', 'Khagrachari', 'Kishoreganj',
  'Kurigram', 'Kushtia', 'Lakshmipur', 'Laxmipur', 'Lalmonirhat', 'Madaripur', 'Magura', 'Manikganj', 'Meherpur',
  'Moulvibazar', 'Maulvibazar', 'Munshiganj', 'Naogaon', 'Narail', 'Narsingdi', 'Natore', 'Netrokona', 'Nilphamari',
  'Noakhali', 'Pabna', 'Panchagarh', 'Patuakhali', 'Pirojpur', 'Rajbari', 'Rangamati', 'Satkhira', 'Shariatpur',
  'Sherpur', 'Sirajganj', 'Sunamganj', 'Tangail', 'Thakurgaon',
];

/// Letters that are often the end of a name, such as "CO" and "IN", are left out.
final _country = RegExp(r'\s(?:BD|US|USA|GB|UK|SG|SA|AE|MY|TH|LK|NP|PK|TR|QA|KW|HK|JP|KR|CA|AU|IE|NL|LU)$');
String _oneOf(Iterable<String> words) => words.map(RegExp.escape).join('|');
final _cutCities = {
  for (final city in _cities) (city.length > _cutTo ? city.substring(0, _cutTo) : city).trim().toUpperCase(),
};
// "University of Dhaka" is a name of its own.
const _notPartOfName = r'(?<!\b(?:of|in|at|the|and|new)\s)(?<![&-]\s?)';
final _city = _anyCase('\\s$_notPartOfName(?:${_oneOf([..._cities, ..._districts])})\$');
final _cutCity = RegExp('\\s$_notPartOfName(?:${_oneOf(_cutCities)})\$');

/// A name that fills its 25 places runs into the city: "Sample Family Restaurant1DHAKA".
final _gluedCity = RegExp('(?<=^.{25})(?:${_oneOf(_cutCities)})[A-Z]*\$');

/// A city written straight after a word in capitals: "SAMPLE LTDDhaka".
final _joinedCity = RegExp('(?<=[A-Z]{2})(?:${_oneOf(_cities.where((c) => !c.contains(' ')))})\$');
final _ends = [
  RegExp(r'\s+(?:https?://)?(?:[\w-]+\.)+[A-Za-z]{2,}(?:/\S*)?$'), // help.shop.example, g.co/
  RegExp(r'\s+\+\d[\d-]*$'),
  RegExp(r'\s+\(?\d[\d()-]{6,}$'),
  RegExp(r'\s+[*Xx]{3,}\d*$'),
];

/// A shop's name without the city, country, phone number or web address after it.
String shopName(String written) {
  var name = written.trim();
  while (true) {
    var shorter = name.replaceFirst(_gluedCity, '').replaceFirst(_joinedCity, '');
    for (final end in [..._ends, _country, _city, _cutCity]) {
      shorter = shorter.replaceFirst(end, '').trimRight();
    }
    shorter = shorter.replaceFirst(RegExp(r'[\s,*-]+$'), '');
    // What is left must still be a name.
    if (shorter == name || RegExp(r'\p{L}', unicode: true).allMatches(shorter).length < 2) return name;
    name = shorter;
  }
}

/// "To: A/C ***5555, SOMEONE'S NAME, THEIR BANK, reason", as some banks write in the remarks.
final _personAfterAccount = _anyCase(
  r"\bto\s*:?\s*a/c(?:\s*no\.?)?\s*:?\s*[\dX*-]{3,}\s*,\s*([A-Z][A-Z.' -]{2,}?)\s*,",
);

/// The person money was sent to, as the remarks name them.
RegExpMatch? personIn(String remarks) => _personAfterAccount.firstMatch(remarks);

final _companyEnding = _anyCase(r'[\s,]+(?:plc|ltd|limited|inc)\b\.?');
final _aboutTheMail = _anyCase(
  r'\b(?:no-?\s?reply|do not reply|(?:apps?|sms|e-?mail|transaction|txn)\s+(?=alerts?|notif)|alerts?|notifications?|notify|e-?statements?|receipts?|customer (?:care|service)|support)\b',
);

/// The name a bank writes its emails under, without "PLC", "Alerts" and the like. Empty when it says nothing.
String bankName(String written) {
  if (written.contains('@')) return '';
  final name = written
      .replaceAll(_companyEnding, '')
      .replaceAll(_aboutTheMail, ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'^[\s.,:|-]+|[\s.,:|-]+$'), '');
  if (name.toLowerCase() == 'bank') return '';
  // An app or department after the bank's name, as in "Sample Bank Mobile". "Bank of Samples" and "Bank Sample" stay whole.
  final bank = _anyCase(r'^\S.*?\bbank\b').firstMatch(name)?[0];
  return bank != null && !bank.toLowerCase().startsWith('bank') ? bank : name;
}

/// Words that are never an abbreviation in a bank's name.
const _plainWords = {'BANK', 'CARD', 'CITY', 'THE', 'OF', 'AND', 'FOR'};

/// "SAMPLES BANK" becomes "Samples Bank". Short words such as "ABC" stay, because banks go by their letters, and so does
/// a name that mixes cases.
String withoutShouting(String name) {
  if (name.contains(RegExp('[a-z]'))) return name;
  return name.replaceAllMapped(RegExp("[A-Z][A-Z']*"), (match) {
    final word = match[0]!;
    final isShort = word.length <= 4 && !_plainWords.contains(word);
    return isShort ? word : word[0] + word.substring(1).toLowerCase();
  });
}
