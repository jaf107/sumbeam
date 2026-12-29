/// What a piece of a message decided. The names are the server's.
enum PieceKind { kind, amount, shop, account, card, date, balance }

/// Some words of a message that Sumbeam used.
class Piece {
  const Piece(this.what, this.words, {this.says, this.start, this.end});

  final PieceKind what;
  final String words;

  /// Only for [PieceKind.kind]: what the words mean, such as "spend".
  final String? says;

  /// Where they stand in the text, without [end] itself. Null once the text is deleted.
  final int? start;
  final int? end;
}

/// One message, and what was used of it.
class WhyMessage {
  const WhyMessage({
    required this.isSms,
    required this.sender,
    required this.receivedAt,
    this.text,
    this.deletedOn,
    this.pieces = const [],
    this.gmailLink,
  });

  final bool isSms;

  /// Empty for an SMS that came without one.
  final String sender;

  /// In Dhaka's time.
  final DateTime receivedAt;

  /// Null once it is deleted.
  final String? text;

  /// Null while there is a text, and for an email that was too old to save its text at all.
  final DateTime? deletedOn;

  /// In the order of the text.
  final List<Piece> pieces;

  /// Opens the email in Gmail. The server sends it only for an email without its text.
  final String? gmailLink;

  /// Only an email whose text is gone gets the row, whatever was sent.
  String? get openInGmail => isSms || text != null ? null : gmailLink;
}
