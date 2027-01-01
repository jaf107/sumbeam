import 'days.dart';
import 'entry.dart';
import 'my_money.dart';

/// Payments in one foreign currency that fall close together, such as on a trip.
class Trip {
  const Trip(this.currency, this.payments);

  /// Three letters, such as "SAR".
  final String currency;

  /// The oldest first. A payment that comes every month isn't one of them.
  final List<Entry> payments;

  DateTime get from => payments.first.day;
  DateTime get to => payments.last.day;
  int get amount => payments.fold(0, (sum, e) => sum + e.amount);

  /// Stays the same while the trip's later payments come in.
  String get key => '$currency:${from.toIso8601String().substring(0, 10)}';

  /// "17 Oct to 1 Nov".
  String get dates => '${from.shortName} to ${to.shortName}';

  /// Spent in 2 or more kinds of shop that a trip has, such as Food and Transport. Payments online, such as fees to
  /// several universities, are mostly of one kind. An unsorted payment is of no kind.
  bool get looksLikeTrip => {for (final e in payments) e.category}.where(_tripKinds.contains).length >= 2;
}

/// The categories a trip spends in. Learning, Bills and the rest don't count.
const _tripKinds = {'Food', 'Transport', 'Travel', 'Shopping', 'Household', 'Fun'};

/// Longer between two payments, and they belong to two trips.
const _tripGap = Duration(days: 14);

/// So few, and it isn't asked about as a trip.
const fewestOnATrip = 3;

/// "Saudi riyal" for "SAR". Others show their three letters.
String currencyName(String code) =>
    const {
      'USD': 'US dollar',
      'EUR': 'Euro',
      'GBP': 'British pound',
      'SAR': 'Saudi riyal',
      'AED': 'UAE dirham',
      'INR': 'Indian rupee',
      'THB': 'Thai baht',
      'MYR': 'Malaysian ringgit',
      'SGD': 'Singapore dollar',
      'CAD': 'Canadian dollar',
      'AUD': 'Australian dollar',
      'JPY': 'Japanese yen',
      'CNY': 'Chinese yuan',
      'TRY': 'Turkish lira',
      'NPR': 'Nepali rupee',
      'LKR': 'Sri Lankan rupee',
    }[code] ??
    code;

extension Trips on MyMoney {
  /// The latest trip that none of whose payments has a label yet, unless the person said it wasn't one.
  Trip? get tripToAsk => trips
      .where(
        (trip) =>
            trip.payments.length >= fewestOnATrip &&
            trip.payments.every((e) => e.labels.isEmpty) &&
            !settings.notTrips.contains(trip.key),
      )
      .firstOrNull;

  MyMoney withNotTrip(Trip trip) => copyWith(settings: settings.copyWith(notTrips: {...settings.notTrips, trip.key}));

  /// Every foreign currency that was spent in, the latest first.
  List<String> get foreignCurrencies => {
    for (final entry in latestFirst(entries))
      if (entry.foreign case final foreign? when entry.kind == EntryKind.spent) foreign.currency,
  }.toList();

  /// Spending in [currency] from [from] to [to], both days counted, the oldest first.
  List<Entry> spentIn(String currency, DateTime from, DateTime to) => [
    for (final entry in latestFirst(entries).reversed)
      if (entry.kind == EntryKind.spent &&
          entry.foreign?.currency == currency &&
          !entry.day.isBefore(from) &&
          !entry.day.isAfter(to))
        entry,
  ];

  /// The same shop about a month before or after, or a monthly bill. Such a payment is left out of a trip.
  bool isMonthly(Entry entry) {
    final name = entry.name.toUpperCase();
    if (bills.any((bill) => bill.name.toUpperCase() == name)) return true;
    return entries.any((other) {
      if (other.id == entry.id || other.name.toUpperCase() != name) return false;
      final days = other.day.difference(entry.day).inDays.abs();
      return days >= 25 && days <= 36;
    });
  }

  /// Payments in one foreign currency with less than two weeks between each, apart from monthly ones.
  /// The latest first.
  List<Trip> get trips {
    final found = <Trip>[];
    for (final currency in foreignCurrencies) {
      final payments = [
        for (final entry in spentIn(currency, DateTime.utc(0), DateTime.utc(9999)))
          if (!isMonthly(entry)) entry,
      ];
      var run = <Entry>[];
      for (final entry in payments) {
        if (run.isNotEmpty && entry.day.difference(run.last.day) > _tripGap) {
          found.add(Trip(currency, run));
          run = [];
        }
        run.add(entry);
      }
      if (run.isNotEmpty) found.add(Trip(currency, run));
    }
    return found..sort((a, b) => b.to.compareTo(a.to));
  }
}
