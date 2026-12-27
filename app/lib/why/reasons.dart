import '../money/account.dart';
import '../money/my_money.dart';
import 'why_message.dart';

/// A piece of a message with the reason it was used, ready to show.
typedef Reason = ({Piece piece, String why});

/// Why a message was read the way it was. The page shows these beside the message itself.
class Reasons {
  const Reasons({this.fromSender, this.inText = const []});

  /// The word in the sender's address that gave the account its name.
  final ({int start, int end, String words, String why})? fromSender;
  final List<Reason> inText;

  bool get isEmpty => fromSender == null && inText.isEmpty;
}

/// Why the message belongs to [part], which is [whole] itself or was merged into it.
Reasons whyAccount(WhyMessage message, Account whole, Account part) => Reasons(
  fromSender: _nameIn(message.sender, part),
  inText: [
    for (final piece in message.pieces)
      if (piece.what == PieceKind.card)
        (
          piece: piece,
          why: whole.isCard
              ? 'Why it counts as money you owe. If it’s a debit card, pick Bank.'
              : 'It says card. You chose ${whole.kind.name}, so money in it counts as yours.',
        )
      else if (piece.what == PieceKind.account && _isAbout(piece, part))
        (piece: piece, why: 'Every message with this ending lands in this account'),
  ],
);

/// Why the message became an entry like this one.
Reasons whyEntry(WhyMessage message, MyMoney money) => Reasons(
  inText: [
    for (final piece in message.pieces)
      if (switch (piece.what) {
            PieceKind.amount => 'The amount',
            PieceKind.kind => 'Why it was read as ${_kinds[piece.says] ?? 'a payment'}',
            PieceKind.shop => 'The shop or person',
            PieceKind.account => switch (_accountOf(piece, money)) {
              final account? => 'Why it’s on $account',
              null => 'An account that isn’t in your list',
            },
            PieceKind.date => 'The day',
            // They are about the account, not about this entry.
            PieceKind.card || PieceKind.balance => null,
          }
          case final why?)
        (piece: piece, why: why),
  ],
);

const _kinds = {
  'spend': 'spending',
  'cash_withdrawal': 'cash you took out',
  'card_payment': 'a card bill payment',
  'transfer': 'a move between accounts',
  'transfer_out': 'money sent',
  'transfer_in': 'money in',
  'money_in': 'money in',
  'refund': 'a refund',
};

/// The number may be written as "**3333".
bool _isAbout(Piece piece, Account part) {
  final digits = piece.words.replaceAll(RegExp(r'\D'), '');
  return digits.isNotEmpty && part.endings.any((own) => digits.endsWith(own) || own.endsWith(digits));
}

String? _accountOf(Piece piece, MyMoney money) =>
    money.accounts.where((account) => account.parts.any((part) => _isAbout(piece, part))).firstOrNull?.name;

/// "alerts@samplebank.example" gave "Samplebank". Null when the name came from somewhere else.
({int start, int end, String words, String why})? _nameIn(String sender, Account part) {
  final first = part.firstName.isEmpty ? part.name : part.firstName;
  // The server only ever adds "card" or the last digits to the word.
  final word = first.split(' ').first.toLowerCase();
  final start = word.isEmpty ? -1 : sender.toLowerCase().indexOf(word, sender.indexOf('@') + 1);
  if (start < 0) return null;
  final end = start + word.length;
  return (start: start, end: end, words: sender.substring(start, end), why: 'Where the name $first comes from');
}
