/// A card statement that came as a PDF and was opened (CC18). The PDF itself stays on the phone, and opens on a tap.
class CardStatement {
  const CardStatement({
    required this.id,
    required this.card,
    required this.billedOn,
    required this.lines,
    required this.toCheck,
  });

  final String id;

  /// The card's name.
  final String card;
  final DateTime billedOn;

  /// How many lines the statement has, and how many of them wait in the Inbox.
  final int lines;
  final int toCheck;
}
