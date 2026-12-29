import '../loading/shop_answers.dart';
import '../look/icons.dart';
import '../look/tone.dart';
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

/// The kinds of question that come most often, about the same invented December.
/// [shop] and [dinner] are the ids of entries two of them are about.
List<Question> commonQuestions({required String shop, required String dinner}) {
  final missing = [_entry('missing', 22, 'bKash payment', 'Other', 640, 'bKash', source: EntrySource.noMessage)];
  Entry credited(String name) =>
      _entry('credited', 24, name, 'Income', 140, 'BRAC Bank', kind: EntryKind.income, interest: Interest.added);
  Answer spentOn(String category) => Answer(
    category,
    icon: iconForCategory(category),
    tone: Tone.spending,
    group: 'Spent',
    adds: missing,
  ).withCategory(category);
  Answer movedTo(String account, AppIcon icon) => Answer(
    account,
    icon: icon,
    tone: Tone.moved,
    group: 'Moved',
    done: 'Moved to $account',
    adds: [
      _entry('missing', 22, 'Move to $account', 'Transfer', 640, 'bKash', kind: EntryKind.moved, toAccount: account),
    ],
  );
  return [
    Question(
      id: 'credited',
      title: 'Is this interest or halal profit?',
      short: 'Interest or profit?',
      icon: AppIcon.chart,
      tone: Tone.income,
      amount: '+৳140',
      when: '24 Dec',
      facts: const [(AppIcon.calendar, '24 Dec'), (AppIcon.check, 'Asked just once')],
      account: 'BRAC Bank',
      waiting: taka(140),
      isOnlyForHalal: true,
      seen: const [Seen(AppIcon.mail, 'Email from BRAC Bank', 'Your account was credited', '৳140')],
      answers: [
        Answer(
          'Interest',
          icon: AppIcon.gift,
          effect: Effect.none,
          done: 'Kept out of your income',
          adds: [credited('Bank interest')],
          isIslamic: false,
        ),
        Answer(
          'Halal profit',
          icon: AppIcon.check,
          tone: Tone.income,
          effect: Effect.moreIncome,
          done: 'Counted as income',
          adds: [credited('Halal profit')],
          isIslamic: true,
        ),
      ],
    ),
    Question(
      id: 'missing',
      title: 'Where did it go?',
      icon: AppIcon.phone,
      tone: Tone.spending,
      amount: '−৳640',
      when: '22 Dec',
      facts: const [(AppIcon.calendar, '21 to 23 Dec'), (AppIcon.message, 'No message')],
      waiting: taka(640),
      account: 'bKash',
      accountNote: '৳640 not explained yet',
      seenName: 'Before and after',
      seen: const [
        Seen(AppIcon.heart, 'Lazz Pharma', '21 Dec', '−৳460', Tone.spending),
        Seen.gap('21 to 23 Dec', '−৳640'),
        Seen(AppIcon.food, 'Tehari Ghar', '23 Dec', '−৳300', Tone.spending),
      ],
      answers: [
        spentOn('Food'),
        spentOn('Shopping'),
        Answer('More', icon: AppIcon.other, tone: Tone.spending, group: 'Spent', adds: missing, needs: Needs.category),
        movedTo('Cash', AppIcon.cash),
        movedTo('BRAC Bank', AppIcon.bank),
        movedTo('Trust Bank', AppIcon.bank),
      ],
    ),
    Question(
      id: 'twice',
      title: 'Did you pay North End twice?',
      short: 'Paid twice?',
      icon: AppIcon.list,
      tone: Tone.spending,
      amount: '−৳460',
      when: '20 Dec',
      facts: const [(AppIcon.calendar, '20 Dec, 8:41 pm'), (AppIcon.food, 'North End')],
      account: 'BRAC card',
      waiting: taka(460),
      seen: const [
        Seen(AppIcon.mail, 'North End', '20 Dec, 8:41:05 pm', '−৳460', Tone.spending),
        Seen(AppIcon.mail, 'North End', '20 Dec, 8:41:45 pm', '−৳460', Tone.spending),
      ],
      answers: [
        Answer(
          'Two payments',
          icon: AppIcon.list,
          tone: Tone.spending,
          effect: Effect.moreSpending,
          done: 'Kept as two entries',
          adds: [_entry('twice', 20, 'North End', 'Food', 460, 'BRAC card')],
        ),
        const Answer('Just one', effect: Effect.none, done: 'Merged into one'),
      ],
    ),
    Question(
      id: 'moved',
      title: 'Did you move this to yourself?',
      short: 'Moved to yourself?',
      icon: AppIcon.swap,
      tone: Tone.moved,
      amount: '৳20,000',
      when: '18 Dec',
      facts: const [(AppIcon.calendar, '18 Dec'), (AppIcon.swap, 'To Trust Bank')],
      account: 'BRAC Bank',
      isLikely: true,
      waiting: taka(20000),
      why: 'Same amount',
      related: const [Seen(AppIcon.bank, 'Trust Bank', '19 Dec', '+৳20,000', Tone.income)],
      seen: const [
        Seen(AppIcon.bank, 'BRAC Bank', '18 Dec', '−৳20,000', Tone.spending),
        Seen(AppIcon.bank, 'Trust Bank', '19 Dec', '+৳20,000', Tone.income),
      ],
      answers: [
        Answer(
          'Yes',
          tone: Tone.moved,
          effect: Effect.none,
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
        Answer(
          'No, I paid',
          icon: AppIcon.close,
          tone: Tone.spending,
          effect: Effect.moreSpending,
          adds: [_entry('moved', 18, 'Bank transfer', 'Other', 20000, 'BRAC Bank')],
          needs: Needs.category,
        ),
      ],
    ),
    Question(
      id: 'shop',
      title: 'What was M S Enterprise?',
      short: 'M S Enterprise',
      icon: AppIcon.shopping,
      tone: Tone.spending,
      amount: '−৳1,250',
      when: '23 Dec',
      facts: const [(AppIcon.calendar, '23 Dec, 8:55 pm')],
      account: 'BRAC card',
      answers: shopAnswers(shop, guessed: 'Household'),
    ),
    Question(
      id: 'friend',
      title: 'Is someone paying you back for part of Sultan’s Dine?',
      short: 'For Sultan’s Dine?',
      icon: AppIcon.food,
      tone: Tone.income,
      amount: '+৳600',
      when: '17 Dec',
      facts: const [(AppIcon.calendar, '17 Dec, 6:02 pm'), (AppIcon.person, 'Someone')],
      account: 'bKash',
      waiting: taka(600),
      why: 'Just before it',
      relatedName: 'You paid',
      related: [Seen(AppIcon.food, 'Sultan’s Dine', '16 Dec, 9:10 pm', '−৳1,200', Tone.spending, dinner)],
      seen: [
        Seen(AppIcon.food, 'Sultan’s Dine', '16 Dec, 9:10 pm', '−৳1,200', Tone.spending, dinner),
        const Seen(AppIcon.person, 'Someone', '17 Dec, 6:02 pm', '+৳600', Tone.income),
      ],
      answers: [
        Answer(
          'Yes, paid back',
          tone: Tone.moved,
          effect: Effect.lessSpending,
          result: 'Purchase becomes ৳600',
          done: 'Sultan’s Dine, now ৳600',
          change: EntryChange(dinner, paidBack: taka(600)),
        ),
        Answer(
          'No, new money',
          icon: AppIcon.close,
          tone: Tone.income,
          effect: Effect.moreIncome,
          result: '+৳600 income',
          done: 'Money in, +৳600',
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

/// Some that come now and then.
final rareQuestions = [
  Question(
    id: 'failed',
    title: 'Did this payment fail?',
    short: 'Daraz failed?',
    icon: AppIcon.back,
    tone: Tone.spending,
    amount: '−৳4,999',
    when: '24 Dec',
    facts: const [(AppIcon.calendar, '24 Dec, 3:10 pm'), (AppIcon.back, 'The money came back')],
    account: 'EBL card',
    isLikely: true,
    waiting: taka(4999),
    seen: const [Seen(AppIcon.shopping, 'Daraz', '24 Dec, 3:10 pm', '−৳4,999', Tone.spending)],
    answers: [
      const Answer(
        'Yes, it failed',
        icon: AppIcon.back,
        tone: Tone.moved,
        effect: Effect.none,
        done: 'Removed, not spending',
      ),
      Answer(
        'No, I paid',
        icon: AppIcon.close,
        tone: Tone.spending,
        effect: Effect.moreSpending,
        done: 'Counted as Shopping',
        adds: [_entry('failed', 24, 'Daraz', 'Shopping', 4999, 'EBL card')],
      ),
    ],
  ),
  Question(
    id: 'unclear',
    title: 'How much was this payment?',
    short: 'How much was it?',
    icon: AppIcon.message,
    when: '22 Dec',
    facts: const [(AppIcon.calendar, '22 Dec, 5:02 pm'), (AppIcon.message, 'SMS, not clear')],
    detail: 'Trust Bank SMS, 22 December. Not clear.',
    account: 'Trust Bank',
    waiting: null,
    answers: [
      Answer(
        'Type it',
        icon: AppIcon.note,
        tone: Tone.spending,
        effect: Effect.moreSpending,
        adds: [_entry('unclear', 22, 'Trust Bank payment', 'Not sorted', 0, 'Trust Bank', source: EntrySource.sms)],
        needs: Needs.amount,
      ),
      const Answer('Not a payment', icon: AppIcon.close, effect: Effect.none, done: 'Ignored'),
    ],
  ),
];

/// Three colleagues who paid their part of one dinner. [dinner] is its id.
Question sharedDinner(String dinner) {
  final parts = [
    for (final (i, date) in [13, 13, 14].indexed)
      _entry(
        'part$i',
        date,
        'Colleague ${i + 1}',
        'Income',
        300,
        'bKash',
        kind: EntryKind.income,
        source: EntrySource.sms,
      ),
  ];
  return Question(
    id: 'shared',
    title: 'Is this their share?',
    short: 'Shared Sultan’s Dine?',
    icon: AppIcon.people,
    tone: Tone.income,
    amount: '+৳900',
    when: '14 Dec',
    facts: const [(AppIcon.calendar, '13 to 14 Dec'), (AppIcon.people, '3 payments')],
    account: 'bKash',
    waiting: taka(900),
    holds: parts,
    why: 'Adds up',
    related: [Seen(AppIcon.food, 'Sultan’s Dine', '12 Dec, 9:10 pm', '−৳1,200', Tone.spending, dinner)],
    parts: parts,
    partsOf: taka(1200),
    answers: [
      Answer(
        'Yes',
        tone: Tone.moved,
        effect: Effect.lessSpending,
        done: 'Sultan’s Dine, now ৳300',
        change: EntryChange(dinner, paidBack: taka(900)),
      ),
      Answer(
        'No',
        icon: AppIcon.close,
        tone: Tone.income,
        effect: Effect.moreIncome,
        done: 'Money in, +৳900',
        adds: parts,
      ),
    ],
  );
}

/// Money came back on a card and nothing says why.
Question cardWentUp(List<Entry> purchases) => Question(
  id: 'rise',
  title: 'Your card went up. Why?',
  short: 'Card went up',
  icon: AppIcon.card,
  tone: Tone.moved,
  amount: '+৳1,150',
  when: '12 Dec',
  facts: const [(AppIcon.calendar, '11 to 12 Dec'), (AppIcon.mail, 'No message')],
  account: 'BRAC card',
  waiting: taka(1150),
  seenName: 'Before and after',
  seen: const [
    Seen(AppIcon.swap, 'Bill paid', '11 Dec', '+৳4,000', Tone.moved),
    Seen.gap('11 to 12 Dec', '+৳1,150'),
    Seen(AppIcon.food, 'North End', '12 Dec', '−৳460', Tone.spending),
  ],
  answers: [
    Answer(
      'Refund',
      icon: AppIcon.back,
      tone: Tone.moved,
      effect: Effect.lessSpending,
      asks: 'Which one came back?',
      needs: Needs.option,
      options: [
        for (final purchase in purchases)
          Answer(
            purchase.name,
            icon: iconForCategory(purchase.category),
            detail: purchase.day.shortName,
            amount: showTaka(purchase.amount),
            done: '${purchase.name}, now ${showTaka(purchase.amount - taka(1150))}',
            change: EntryChange(purchase.id, paidBack: taka(1150)),
          ),
        const Answer('Not here', icon: AppIcon.other, done: 'Refund, left out of your totals'),
      ],
    ),
    const Answer('Bill paid', icon: AppIcon.bill, tone: Tone.moved, effect: Effect.none, done: 'Card bill paid'),
    const Answer('Other', icon: AppIcon.other, effect: Effect.none, done: 'Left out of your totals'),
  ],
);
