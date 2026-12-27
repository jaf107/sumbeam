import 'package:flutter/widgets.dart';

import '../coming_up/arrived.dart';
import '../entries/ask.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/changes.dart';
import '../money/coming_up.dart';
import '../money/money_store.dart';
import '../money/question.dart';
import '../shared/account_badge.dart';
import '../shared/ask_amount.dart';
import '../shared/choice_sheet.dart';
import '../shared/open_page.dart';
import '../shared/tap_area.dart';

/// Saves an answer. When it needs one thing more, such as a category, that is asked first.
void giveAnswer(BuildContext context, Question question, Answer answer, {VoidCallback? onSaved}) {
  final store = MoneyScope.read(context);
  void save(Answer complete) {
    final one = complete.settles == null ? null : store.now.expectedCalled(complete.settles!);
    store.change(store.now.withAnswer(question.id, complete));
    final amount = complete.adds.fold(0, (sum, entry) => sum + entry.amount);
    if (one != null && amount > 0 && context.mounted) askIfFromNowOn(context, one, amount);
    onSaved?.call();
  }

  switch (answer.needs) {
    case Needs.nothing:
      save(answer);
    case Needs.category:
      askCategory(
        context,
        title: 'What was it for?',
        tone: answer.tone,
        onChoose: (category) => save(answer.withCategory(category)),
      );
    case Needs.incomeKind:
      askIncomeKind(context, tone: answer.tone, onChoose: (kind) => save(answer.withKind(kind)));
    case Needs.amount:
      openFullPage(
        context,
        AskAmount(
          title: question.title,
          help: (_) => question.detail,
          onSave: (amount) => save(answer.withAmount(amount)),
        ),
      );
    case Needs.option:
      showSheet(
        context,
        title: answer.asks,
        content: (sheet) => Column(
          spacing: 8,
          children: [
            for (final option in answer.options)
              _OptionRow(
                option,
                onTap: () {
                  Navigator.pop(sheet);
                  save(option);
                },
              ),
          ],
        ),
      );
  }
}

void takeBack(BuildContext context, Question question) {
  final store = MoneyScope.read(context);
  store.change(store.now.withoutAnswer(question.id));
}

/// One of several purchases or accounts to pick from.
class _OptionRow extends StatelessWidget {
  const _OptionRow(this.option, {required this.onTap});

  final Answer option;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return TapArea(
      onTap: onTap,
      label: [option.name, option.detail, option.amount].where((part) => part.isNotEmpty).join(', '),
      child: Container(
        constraints: const BoxConstraints(minHeight: 62),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: look.box(look.tint),
        child: Row(
          spacing: 12,
          children: [
            RoundIcon(option.icon, Fill(look.page, look.ink)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Words(option.name, heavy: true),
                  if (option.detail.isNotEmpty) Words(option.detail, size: WordSize.small, color: look.quietInk),
                  if (hasLargeText(context)) Words(option.amount, heavy: true),
                ],
              ),
            ),
            if (!hasLargeText(context)) Words(option.amount, heavy: true),
          ],
        ),
      ),
    );
  }
}
