import '../look/icons.dart';
import '../money/account.dart';
import '../money/card_limit.dart';
import '../money/days.dart';
import '../money/entry.dart';
import '../money/question.dart';

/// "Does this card have a dollar limit?" (CC19), about the foreign purchase the reader asks for. Either answer sets
/// how the card's limit works, and "Card limit" can change it later. Null once the person chose on that page, unless
/// a newer alert disagrees: that one's key holds the alert.
Question? limitQuestion(String id, Account card, Entry purchase, AppIcon icon) {
  if (card.limit.isChosen && !id.startsWith('limit_kind:${card.key}:')) return null;
  final foreign = purchase.foreign;
  return Question(
    id: id,
    title: 'Does this card have a dollar limit?',
    short: 'Dollar limit?',
    icon: AppIcon.card,
    amount: foreign == null
        ? ''
        : foreign.currency == 'USD'
        ? showDollars(foreign.minor)
        : foreign.text,
    when: purchase.day.shortName,
    facts: [(icon, purchase.shownName), (AppIcon.calendar, purchase.day.longName)],
    account: card.name,
    answers: [
      Answer(
        'Yes, taka and dollar',
        effect: Effect.none,
        limitOf: card.name,
        limitKind: LimitKind.parts,
        done: 'Taka and dollar',
      ),
      Answer(
        'No, one limit',
        icon: AppIcon.close,
        effect: Effect.none,
        limitOf: card.name,
        limitKind: LimitKind.one,
        done: 'One limit',
      ),
    ],
  );
}
