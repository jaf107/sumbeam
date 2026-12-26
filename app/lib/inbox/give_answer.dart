import 'package:flutter/widgets.dart';

import '../entries/ask.dart';
import '../money/changes.dart';
import '../money/money_store.dart';
import '../money/question.dart';
import '../shared/ask_amount.dart';
import '../shared/open_page.dart';

/// Saves an answer. When it needs a category or an amount, that is asked first.
void giveAnswer(BuildContext context, Question question, Answer answer) {
  final store = MoneyScope.read(context);
  void save(Answer complete) => store.change(store.now.withAnswer(question.id, complete));
  switch (answer.needs) {
    case Needs.nothing:
      save(answer);
    case Needs.category:
      askCategory(context, title: 'What was it for?', onChoose: (category) => save(answer.withCategory(category)));
    case Needs.amount:
      openFullPage(
        context,
        AskAmount(
          title: question.title,
          help: (_) => question.detail,
          onSave: (amount) => save(answer.withAmount(amount)),
        ),
      );
  }
}

void takeBack(BuildContext context, Question question) {
  final store = MoneyScope.read(context);
  store.change(store.now.withoutAnswer(question.id));
}
