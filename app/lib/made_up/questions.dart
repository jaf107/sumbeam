import '../look/icons.dart';
import '../money/days.dart';
import '../money/entry.dart';
import '../money/question.dart';
import '../money/taka.dart';

DateTime _dec(int date) => day(2026, 12, date);

Entry _entry(
  String id,
  int date,
  String name,
  String category,
  int amount,
  String account, {
  EntryKind kind = EntryKind.spent,
  String? toAccount,
  EntrySource source = EntrySource.email,
  Interest? interest,
}) => Entry(
  id: id,
  kind: kind,
  day: _dec(date),
  name: name,
  category: category,
  amount: taka(amount),
  account: account,
  toAccount: toAccount,
  source: source,
  interest: interest,
);

/// The five kinds of question that come most often, about the same invented December.
/// [shop] and [dinner] are the ids of entries two of them are about.
List<Question> commonQuestions({required String shop, required String dinner}) {
  final missing = [_entry('missing', 22, 'bKash payment', 'Other', 640, 'bKash', source: EntrySource.noMessage)];
  Entry credited(String name) =>
      _entry('credited', 24, name, 'Income', 140, 'BRAC Bank', kind: EntryKind.income, interest: Interest.added);
  return [
    Question(
      id: 'credited',
      title: 'Is this ৳140 interest or halal profit?',
      detail: 'BRAC Bank, 24 December. Asked just once.',
      waiting: taka(140),
      isOnlyForHalal: true,
      seen: const [Seen(AppIcon.mail, 'Email from BRAC Bank', 'Your account was credited', '৳140')],
      answers: [
        Answer('Interest', done: 'Kept out of your income', adds: [credited('Bank interest')], isIslamic: false),
        Answer('Halal profit', done: 'Counted as income', adds: [credited('Halal profit')], isIslamic: true),
      ],
    ),
    Question(
      id: 'missing',
      title: '৳640 left bKash',
      detail: 'No message, 21 to 23 December',
      waiting: taka(640),
      account: 'bKash',
      accountNote: '৳640 not explained yet',
      seen: const [
        Seen(AppIcon.phone, 'Balance on 21 December', 'bKash SMS', '৳3,790'),
        Seen(AppIcon.phone, 'Balance on 23 December', 'bKash SMS', '৳3,150'),
      ],
      answers: [
        Answer('Shopping', adds: missing).withCategory('Shopping'),
        Answer('Food', adds: missing).withCategory('Food'),
        Answer('Other', adds: missing, needs: Needs.category),
      ],
    ),
    Question(
      id: 'twice',
      title: '৳460 twice at North End',
      detail: '40 seconds apart, with no balance to check',
      waiting: taka(460),
      seen: const [
        Seen(AppIcon.mail, 'Email from BRAC Bank', '8:41:05 pm', '৳460'),
        Seen(AppIcon.mail, 'Email from BRAC Bank', '8:41:45 pm', '৳460'),
      ],
      answers: [
        Answer(
          'Two payments',
          done: 'Kept as two entries',
          adds: [_entry('twice', 20, 'North End', 'Food', 460, 'BRAC card')],
        ),
        const Answer('Just one', done: 'Merged into one'),
      ],
    ),
    Question(
      id: 'moved',
      title: 'Did you move ৳20,000 to yourself?',
      detail: 'BRAC Bank to Trust Bank, 18 December',
      isLikely: true,
      waiting: taka(20000),
      seen: const [
        Seen(AppIcon.mail, 'BRAC Bank, money out', '18 December', '৳20,000'),
        Seen(AppIcon.mail, 'Trust Bank, money in', '19 December', '৳20,000'),
      ],
      answers: [
        Answer(
          'Yes, transfer',
          done: 'Moved, not spent',
          adds: [
            _entry(
              'moved',
              18,
              'Move to Trust Bank',
              'Transfer',
              20000,
              'BRAC Bank',
              kind: EntryKind.moved,
              toAccount: 'Trust Bank',
            ),
          ],
        ),
        Answer('No', adds: [_entry('moved', 18, 'Bank transfer', 'Other', 20000, 'BRAC Bank')], needs: Needs.category),
      ],
    ),
    Question(
      id: 'shop',
      title: 'What is M S Enterprise?',
      detail: '৳1,250 on your BRAC card, already counted',
      seen: const [Seen(AppIcon.mail, 'Email from BRAC Bank', '1,250 BDT at M S ENTERPRISE', '8:55 pm')],
      answers: [
        Answer('Food', change: EntryChange(shop)).withCategory('Food'),
        Answer('Shopping', change: EntryChange(shop)).withCategory('Shopping'),
        Answer('Other', change: EntryChange(shop), needs: Needs.category),
      ],
    ),
    Question(
      id: 'friend',
      title: 'A friend sent ৳600',
      detail: 'Their share of Sultan’s Dine, 16 December?',
      waiting: taka(600),
      seen: const [
        Seen(AppIcon.message, 'bKash SMS, money received', '17 December', '৳600'),
        Seen(AppIcon.food, 'Sultan’s Dine', '16 December, BRAC card', '৳1,200'),
      ],
      answers: [
        Answer(
          'Yes, their share',
          done: 'Taken off Sultan’s Dine',
          change: EntryChange(dinner, paidBack: taka(600)),
        ),
        Answer(
          'No, money in',
          done: 'Counted as money in',
          adds: [
            _entry(
              'friend',
              17,
              'From a friend',
              'Income',
              600,
              'bKash',
              kind: EntryKind.income,
              source: EntrySource.sms,
            ),
          ],
        ),
      ],
    ),
  ];
}

/// Two that come now and then.
final rareQuestions = [
  Question(
    id: 'failed',
    title: 'Did the ৳4,999 Daraz payment fail?',
    detail: 'The money came back the same day',
    isLikely: true,
    waiting: taka(4999),
    seen: const [
      Seen(AppIcon.mail, 'Email from EBL', '4,999 BDT at DARAZ', '3:10 pm'),
      Seen(AppIcon.card, 'EBL card balance', 'Back to the earlier amount', '6:00 pm'),
    ],
    answers: [
      const Answer('Yes, remove it', done: 'Removed, not spending'),
      Answer(
        'No, I paid',
        done: 'Counted as Shopping',
        adds: [_entry('failed', 24, 'Daraz', 'Shopping', 4999, 'EBL card')],
      ),
    ],
  ),
  Question(
    id: 'unclear',
    title: 'How much was this payment?',
    detail: 'Trust Bank SMS, 22 December. Not clear.',
    waiting: null,
    seen: const [Seen(AppIcon.message, 'Trust Bank SMS', '22 December, 5:02 pm', 'Unclear')],
    answers: [
      Answer(
        'Type the amount',
        adds: [_entry('unclear', 22, 'Trust Bank payment', 'Not sorted', 0, 'Trust Bank', source: EntrySource.sms)],
        needs: Needs.amount,
      ),
      const Answer('Not a payment', done: 'Ignored'),
    ],
  ),
];
