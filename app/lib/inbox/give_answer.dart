import 'package:flutter/widgets.dart';

import '../accounts/card_limit_page.dart';
import '../accounts/correct_amount.dart';
import '../coming_up/arrived.dart';
import '../entries/ask.dart';
import '../entries/parts_page.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/changes.dart';
import '../money/coming_up.dart';
import '../money/days.dart';
import '../money/money_store.dart';
import '../money/monthly.dart';
import '../money/my_money.dart';
import '../money/question.dart';
import '../money/taka.dart';
import '../shared/account_badge.dart';
import '../shared/ask_amount.dart';
import '../shared/choice_sheet.dart';
import '../shared/open_page.dart';
import '../shared/tap_area.dart';
import '../shared/when_sheet.dart';

/// Saves an answer. When it needs one thing more, such as a category, that is asked first.
///
/// When other open questions from the same shop have this answer too, a notice offers to give it to them.
void giveAnswer(BuildContext context, Question question, Answer answer, {VoidCallback? onSaved}) {
  final store = MoneyScope.read(context);
  void save(Answer complete, [Answer Function(Answer)? fill]) {
    final one = complete.settles == null ? null : store.now.expectedCalled(complete.settles!);
    final more = fill == null ? const <Question>[] : _sameFrom(store.now, question, answer);
    final next = store.now.withAnswer(question.id, complete);
    if (more.isEmpty) {
      store.change(next);
    } else {
      store.change(
        next,
        notice: 'Same for ${more.length} more from ${question.from}?',
        yes: () {
          // Only those still open, in case one was answered while the notice showed.
          final open = {for (final q in store.now.openQuestions) q.id};
          final left = [...more.where((q) => open.contains(q.id))];
          store.change(
            store.now.withAnswers({for (final q in left) q.id: fill!(q.sameAs(answer)!)}),
            notice: '${left.length} more answered',
          );
        },
      );
    }
    final amount = complete.adds.fold(0, (sum, entry) => sum + entry.amount);
    if (one != null && amount > 0 && context.mounted) askIfFromNowOn(context, one, amount);
    onSaved?.call();
  }

  switch (answer.needs) {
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
    case Needs.dueDay:
      final card = store.now.accounts.where((a) => a.name == answer.billOf).firstOrNull;
      final bill = card?.bill;
      if (card == null || bill == null) return;
      askDateOfMonth(
        context,
        title: 'When is it due?',
        text: '${showTaka(bill.amount)}, on which day of the month?',
        onChoose: (date) {
          final dueOn = nextMonthly(date, after: bill.arrivedOn.plusDays(-1));
          store.change(
            store.now.withAnswer(question.id, answer.withDueOn(dueOn)),
            notice: 'Due on the ${ordinal(date)}. Next bills use the same day.',
          );
          onSaved?.call();
        },
      );
    // The question goes, and the page to correct it opens. If the gap stays, it asks again.
    case Needs.owed:
      save(answer);
      askForAmount(context, answer.account!);
    case Needs.limit:
      save(answer);
      openFullPage(context, CardLimitPage(answer.account!.name));
    case Needs.parts:
      save(answer);
      openPage(context, PartsPage(answer.change!.entryId));
    default:
      _complete(context, answer, (fill) => save(fill(answer), fill));
  }
}

/// Gives one answer to all [questions], asking what it needs only once. Each gets it as if answered by hand.
void giveSameAnswer(BuildContext context, List<Question> questions, Answer answer, {VoidCallback? onSaved}) {
  final store = MoneyScope.read(context);
  _complete(context, answer, (fill) {
    store.change(
      store.now.withAnswers({for (final q in questions) q.id: fill(q.sameAs(answer)!)}),
      notice: questions.length == 1 ? '1 answered' : '${questions.length} answered',
    );
    onSaved?.call();
  });
}

/// Asks for the category or the kind of income an answer needs, and says how to fill it into any answer of its kind.
void _complete(BuildContext context, Answer answer, ValueChanged<Answer Function(Answer)> onDone) {
  switch (answer.needs) {
    case Needs.category:
      askCategory(
        context,
        title: 'What was it for?',
        tone: answer.tone,
        onChoose: (category) => onDone((one) => one.withCategory(category)),
      );
    case Needs.incomeKind:
      askIncomeKind(context, tone: answer.tone, onChoose: (kind) => onDone((one) => one.withKind(kind)));
    default:
      onDone((one) => one);
  }
}

/// The other open questions from the same shop that have an answer of the same kind.
List<Question> _sameFrom(MyMoney money, Question question, Answer answer) {
  if (question.from == null || question.sameAs(answer) == null) return const [];
  return [
    for (final other in money.openQuestions)
      if (other.id != question.id && other.from == question.from && other.sameAs(answer) != null) other,
  ];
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
