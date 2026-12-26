import 'package:flutter/widgets.dart';

import '../accounts/account_page.dart';
import '../accounts/correct_amount.dart';
import '../accounts/investment_page.dart';
import '../accounts/locked_bill.dart';
import '../coming_up/arrived.dart';
import '../coming_up/expected_page.dart';
import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/account.dart';
import '../money/changes.dart';
import '../money/days.dart';
import '../money/coming_up.dart';
import '../money/expected.dart';
import '../money/investment.dart';
import '../money/money_store.dart';
import '../money/my_money.dart';
import '../money/plan_changes.dart';
import '../money/question.dart';
import '../money/source.dart';
import '../money/taka.dart';
import '../settings/source_page.dart';
import '../shared/detail_page.dart';
import '../shared/open_page.dart';
import '../shared/small_button.dart';
import '../shared/small_parts.dart';
import 'give_answer.dart';
import 'question_card.dart';
import 'swipe_page.dart';

/// Everything that waits for an answer.
class InboxScreen extends StatefulWidget {
  const InboxScreen({super.key});

  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen> {
  /// Answered on an earlier visit. What is answered now stays in sight, with Undo.
  late final Set<String> _old;

  @override
  void initState() {
    super.initState();
    final questions = MoneyScope.read(context).now.questions;
    _old = {...questions.where((q) => q.isAnswered).map((q) => q.id)};
  }

  @override
  Widget build(BuildContext context) {
    final money = MoneyScope.of(context).now;
    final open = money.openQuestions;
    final openById = {for (final question in open) question.id: question};
    final shown = [
      for (final question in money.questions)
        if (question.isAnswered && !_old.contains(question.id)) question else ?openById[question.id],
    ];
    final cards = [
      if (money.problem case final source?) _sourceCard(context, source),
      for (final account in money.withoutAmount) _amountCard(context, account),
      for (final card in money.withLockedBill) _lockedBillCard(context, card),
      for (final question in shown) _questionCard(context, question),
      for (final one in money.lateToAsk) _lateCard(context, one, money.today),
      for (final one in money.worthToCheck) _worthCard(context, one),
      if (money.cashToCount case final cash?) _cashCard(context, cash),
    ];
    return DetailPage(
      title: 'Inbox',
      subtitle: _subtitle(money, hasAnswered: shown.isNotEmpty),
      // With one or two, tapping is just as quick.
      corner: open.length > 2
          ? SmallButton('Swipe', icon: AppIcon.swipe, onTap: () => openPage(context, const SwipePage()))
          : null,
      children: cards.isEmpty ? [const _AllClear()] : cards,
    );
  }

  String _subtitle(MyMoney money, {required bool hasAnswered}) {
    final count = money.waitingInInbox;
    if (count == 0) return hasAnswered ? 'All answered' : 'Nothing needs your answer';
    final waiting = money.waitingText;
    if (waiting.isNotEmpty) return '$count to answer. $waiting isn’t in your totals yet.';
    final areAllCounted = money.openQuestions.length == count;
    return areAllCounted ? '$count to answer. Already in your totals.' : '$count to answer.';
  }

  Widget _questionCard(BuildContext context, Question question) => QuestionCard(
    key: ValueKey(question.id),
    title: question.title,
    detail: question.detail,
    done: question.given?.answer.done,
    openLabel: 'See the messages',
    onOpen: () => showSeen(context, question),
    buttons: question.isAnswered
        ? [SmallButton('Undo', onTap: () => takeBack(context, question))]
        : [
            for (final (i, answer) in question.answers.indexed)
              SmallButton(
                answer.name,
                isMain: question.isLikely && i == 0,
                onTap: () => giveAnswer(context, question, answer),
              ),
          ],
  );

  Widget _sourceCard(BuildContext context, Source source) {
    void open() => openPage(context, SourcePage(source.kind));
    return QuestionCard(
      title: source.problem,
      detail: 'Entries from it don’t arrive now',
      openLabel: 'See details',
      onOpen: open,
      buttons: [SmallButton(source.kind == SourceKind.gmail ? 'Reconnect' : 'Check it', onTap: open)],
    );
  }

  Widget _amountCard(BuildContext context, Account account) {
    void open() => openPage(context, AccountPage(account.name));
    return QuestionCard(
      title: 'How much is in ${account.name}?',
      detail: 'Left out of your total until you add it',
      openLabel: 'Open account',
      onOpen: open,
      buttons: [
        SmallButton('Type the amount', onTap: () => askForAmount(context, account)),
        SmallButton('Open account', onTap: open),
      ],
    );
  }

  Widget _lockedBillCard(BuildContext context, Account card) {
    final store = MoneyScope.read(context);
    return QuestionCard(
      title: 'Your ${card.name} bill is here. How much is it?',
      detail: 'The file is locked, so Sumbeam can’t read it',
      openLabel: 'See why',
      onOpen: () => showWhyLocked(context, card),
      buttons: [
        SmallButton('Type the amount', onTap: () => askForBill(context, card)),
        SmallButton(
          'Skip this bill',
          onTap: () => store.change(store.now.withBillSkipped(card.name), notice: 'No reminder for this bill'),
        ),
      ],
    );
  }

  Widget _lateCard(BuildContext context, Expected one, DateTime today) {
    final store = MoneyScope.read(context);
    final amount = one.amount == null ? 'It' : 'About ${showTaka(one.amount!)}';
    return QuestionCard(
      title: one.isSalary ? 'Has your salary come?' : 'Has ${one.name} paid you?',
      detail: '$amount was due ${one.when!.inSentence(today)}',
      openLabel: 'See details',
      onOpen: () => openPage(context, ExpectedPage(one.name)),
      buttons: [
        SmallButton(
          'Not yet',
          onTap: () => store.change(store.now.notYet(one), notice: 'Sumbeam asks again in a week'),
        ),
        SmallButton('Something changed', onTap: () => askWhatHappened(context, one)),
      ],
    );
  }

  Widget _worthCard(BuildContext context, Investment one) {
    final store = MoneyScope.read(context);
    final worth = showTaka(one.value);
    return QuestionCard(
      title: 'What is ${one.name} worth now?',
      detail: '$worth on ${one.checkedOn!.longName}. Asked once a month.',
      openLabel: 'Open investment',
      onOpen: () => openPage(context, InvestmentPage(one.name)),
      buttons: [
        SmallButton('Type the value', onTap: () => askWorth(context, one)),
        SmallButton(
          'Still the same',
          onTap: () =>
              store.change(store.now.withInvestment(one.withWorth(one.value, store.now.today)), notice: 'Still $worth'),
        ),
      ],
    );
  }

  Widget _cashCard(BuildContext context, Account cash) {
    final store = MoneyScope.read(context);
    final amount = showTaka(cash.amount!);
    return QuestionCard(
      title: 'How much cash do you have?',
      detail: 'It should be about $amount. Asked once a week.',
      openLabel: 'Open account',
      onOpen: () => openPage(context, AccountPage(cash.name)),
      buttons: [
        SmallButton(
          'Yes, $amount',
          onTap: () => store.change(store.now.withAmount(cash.name, cash.amount!), notice: 'Counted today'),
        ),
        SmallButton('Different', onTap: () => askForAmount(context, cash)),
      ],
    );
  }
}

class _AllClear extends StatelessWidget {
  const _AllClear();

  @override
  Widget build(BuildContext context) => ListCard(
    children: [
      const CardHeading('You’re up to date'),
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Paragraph(
          'Sumbeam asks here only when it isn’t sure. Everything else sorts itself out.',
          color: Look.of(context).quietInk,
        ),
      ),
    ],
  );
}
