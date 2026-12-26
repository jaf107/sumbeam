import 'package:flutter/widgets.dart';

import '../entries/ask.dart';
import '../money/expected.dart';
import '../money/investment.dart';
import '../money/money_store.dart';
import '../money/plan_changes.dart';
import '../money/taka.dart';
import '../shared/ask_amount.dart';
import '../shared/choice_sheet.dart';
import '../shared/open_page.dart';
import '../shared/when_sheet.dart';

/// Asks how much arrived, then adds it.
void askArrived(BuildContext context, Expected one) {
  if (one.investment case final investment?) return askPayout(context, investment, into: one.into);
  final store = MoneyScope.read(context);
  openFullPage(
    context,
    AskAmount(
      title: 'How much arrived?',
      help: (_) => 'It counts as income in ${one.into}.',
      start: one.amount,
      onSave: (amount) {
        store.change(store.now.withArrived(one, amount), notice: '${showTaka(amount)} added as income');
        if (context.mounted) askIfFromNowOn(context, one, amount);
      },
    ),
  );
}

/// A salary that changed may be a raise. Asks only when it comes every month and isn't what was expected.
void askIfFromNowOn(BuildContext context, Expected one, int amount) {
  final before = one.amount;
  if (!one.everyMonth || before == null || before == amount) return;
  final store = MoneyScope.read(context);
  showQuestion(
    context,
    title: 'Expect ${showTaka(amount)} from now on?',
    text: 'It was ${showTaka(before)} before.',
    firstIsMain: true,
    answers: [
      (
        'Yes, from now on',
        () {
          final now = store.now.expected.where((e) => e.name == one.name).firstOrNull;
          if (now == null) return;
          store.change(
            store.now.withExpected(now.withAmount(amount)),
            notice: '${one.name} is now ${showTaka(amount)}',
          );
        },
      ),
      ('No, only this time', () {}),
    ],
  );
}

/// Asks how much an investment paid. Less than was put in may be a part, so then it asks that too.
void askPayout(BuildContext context, Investment investment, {required String into}) {
  final store = MoneyScope.read(context);
  final putIn = investment.putIn;
  void save(int amount, String notice, {bool isAll = true}) => store.change(
    store.now.withPayout(investment, amount, into: into, isAll: isAll),
    notice: notice,
  );

  openFullPage(
    context,
    AskAmount(
      title: '${investment.name} paid you',
      mayBeZero: true,
      help: (amount) {
        final more = (amount ?? 0) - putIn;
        if (amount == null) return 'It goes into $into.';
        if (more > 0) return '${showTaka(more)} is profit. Only that counts as income.';
        return more == 0 ? 'You got back what you put in.' : '${showTaka(-more)} less than you put in.';
      },
      onSave: (amount) {
        final less = putIn - amount;
        if (less < 0) return save(amount, '${showTaka(-less)} counted as income');
        if (less == 0) return save(amount, 'Marked as finished');
        final lost = 'Finished, ${showTaka(less)} lost';
        if (amount == 0) return save(0, lost);
        if (!context.mounted) return;
        showQuestion(
          context,
          title: 'Is more still coming?',
          text: '${showTaka(amount)} is less than the ${showTaka(putIn)} you put in.',
          firstIsMain: true,
          answers: [
            (
              'Yes, this is a part',
              () => save(amount, '${showTaka(amount)} back, ${showTaka(less)} still in', isAll: false),
            ),
            ('No, that’s all of it', () => save(amount, lost)),
          ],
        );
      },
    ),
  );
}

/// For money that is late.
void askWhatHappened(BuildContext context, Expected one) {
  final store = MoneyScope.read(context);
  final today = store.now.today;
  showQuestion(
    context,
    title: 'What happened?',
    text: '${one.name} was due ${one.when!.inSentence(today)}.',
    firstIsMain: true,
    answers: [
      ('It arrived', () => askArrived(context, one)),
      (
        'It went to another account',
        () => askAccount(
          context,
          title: 'Where did it arrive?',
          withCards: false,
          onChoose: (into) => askArrived(context, one.copyWith(into: into)),
        ),
      ),
      ('There’s a new date', () => askNewWhen(context, one, onlyThisTime: true)),
      ('It isn’t coming', () => stopExpecting(context, one)),
    ],
  );
}

void askNewWhen(BuildContext context, Expected one, {bool onlyThisTime = false}) {
  final store = MoneyScope.read(context);
  askWhen(
    context,
    today: store.now.today,
    onChoose: (chosen) => store.change(
      store.now.withExpected(onlyThisTime && chosen != null ? one.copyWith(when: chosen) : one.withWhen(chosen)),
      notice: chosen == null ? 'No date for now' : 'Expected ${chosen.inSentence(store.now.today)}',
    ),
  );
}

void stopExpecting(BuildContext context, Expected one) {
  final store = MoneyScope.read(context);
  store.change(
    store.now.withoutExpected(one),
    notice: one.isSalary ? 'Salary is left out of Coming up' : '${one.name} is no longer expected',
  );
}
