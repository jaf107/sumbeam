import '../why/why_message.dart';
import 'rows.dart';

/// Turns the server's answer about one message into what the page shows.
WhyMessage readWhy(Row row) => WhyMessage(
  isSms: row['channel'] == 'sms',
  sender: row.text('sender'),
  receivedAt: DateTime.parse(row.text('receivedAt')).toUtc().add(const Duration(hours: 6)),
  text: row.textOrNull('text'),
  deletedOn: row.dayOf('deletedAt'),
  gmailLink: row.textOrNull('gmailLink'),
  pieces: [
    for (final piece in (row['pieces']! as List).cast<Row>())
      // The server may know more kinds than this version of the app.
      if (PieceKind.values.asNameMap()[piece['what']] case final what?)
        Piece(
          what,
          piece.text('words'),
          says: piece.textOrNull('says'),
          start: piece.amount('start'),
          end: piece.amount('end'),
        ),
  ],
);
