/// Amounts are kept in poisha as whole numbers, like in the database. 100 poisha is 1 taka.
/// Numbers with a decimal point would slowly drift when added up.
int taka(int whole) => whole * 100;

/// Before the last three digits, then before every two, as people in Bangladesh write lakh and crore.
final _lakhCommas = RegExp(r'\B(?=(\d\d)*\d{3}$)');
final _thousandCommas = RegExp(r'\B(?=(\d{3})+$)');

/// 12550000 poisha becomes "1,25,500". Poisha are rounded away.
String digits(int poisha) => _whole(poisha).replaceAll(_lakhCommas, ',');

/// Other currencies keep a comma every three digits: 12550000 cents becomes "125,500".
String foreignDigits(int minor) => _whole(minor).replaceAll(_thousandCommas, ',');

String _whole(int hundredths) => (hundredths.abs() / 100).round().toString();

/// 12550000 poisha becomes "৳1,25,500", with a minus sign when it is below zero.
String showTaka(int poisha) => '${poisha < 0 ? '−' : ''}৳${digits(poisha)}';

/// Always with a sign in front: "+৳300" or "−৳300".
String showChange(int poisha) => '${poisha < 0 ? '−' : '+'}৳${digits(poisha)}';
