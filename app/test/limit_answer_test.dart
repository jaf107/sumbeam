import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/loading/limit_question.dart';
import 'package:sumbeam/look/icons.dart';
import 'package:sumbeam/made_up/december.dart';
import 'package:sumbeam/money/card_limit.dart';
import 'package:sumbeam/money/changes.dart';

void main() {
  test('"Does this card have a dollar limit?" sets the kind, keeps the limit, and Undo takes it back', () {
    final card = december.accountCalled('BRAC card')!;
    final purchase = december.entries.firstWhere((e) => e.account == card.name);
    final asked = limitQuestion('limit_kind:${card.key}', card, purchase, AppIcon.shopping);
    expect(asked, isNull, reason: 'the person chose already, so only a newer alert that disagrees asks');

    final unsure = december.withLimit(
      card.name,
      card.limit.withChosen(null, null, taka: card.limit.taka, dollar: null),
    );
    final question = limitQuestion(
      'limit_kind:${card.key}',
      unsure.accountCalled(card.name)!,
      purchase,
      AppIcon.shopping,
    )!;
    final money = unsure.copyWith(questions: [question]);
    final answered = money.withAnswer(question.id, question.answers.first);
    final limit = answered.accountCalled(card.name)!.limit;
    expect((limit.kind, limit.isChosen, limit.taka), (LimitKind.parts, true, card.limit.taka));
    expect(answered.withoutAnswer(question.id).accountCalled(card.name)!.limit.isChosen, isFalse);
  });
}
