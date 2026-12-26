/// Amounts are kept in poisha as whole numbers, like in the database. 100 poisha is 1 taka.
/// Numbers with a decimal point would slowly drift when added up.
int taka(int whole) => whole * 100;

final _everyThirdDigit = RegExp(r'\B(?=(\d{3})+(?!\d))');

/// 12550000 poisha becomes "125,500". Poisha are rounded away.
String digits(int poisha) => (poisha.abs() / 100).round().toString().replaceAll(_everyThirdDigit, ',');

/// 12550000 poisha becomes "৳125,500", with a minus sign when it is below zero.
String showTaka(int poisha) => '${poisha < 0 ? '−' : ''}৳${digits(poisha)}';

/// Always with a sign in front: "+৳300" or "−৳300".
String showChange(int poisha) => '${poisha < 0 ? '−' : '+'}৳${digits(poisha)}';
