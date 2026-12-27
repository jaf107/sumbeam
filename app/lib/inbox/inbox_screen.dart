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
import '../money/entry.dart';
import '../money/coming_up.dart';
import '../money/expected.dart';
import '../money/investment.dart';
import '../money/money_store.dart';
import '../money/my_money.dart';
import '../money/plan_changes.dart';
import '../money/question.dart';
import '../money/setup_left.dart';
import '../money/source.dart';
import '../money/taka.dart';
import '../settings/source_page.dart';
import '../setup/finish_setup_page.dart';
import '../shared/big_button.dart';
import '../shared/detail_page.dart';
import '../shared/open_page.dart';
import '../shared/small_button.dart';
import '../shared/small_parts.dart';
import '../shared/split_page.dart';
import 'about.dart';
import 'filter_bar.dart';
import 'give_answer.dart';
import 'question_card.dart';
import 'swipe_page.dart';

/// Everything that waits for an answer. What is only set up once is behind a line of its own at the top.
class InboxScreen extends StatefulWidget {
  const InboxScreen({super.key});

  /// What is behind the first card, which is open beside the list at first. The order is the one in `build`.
  static Widget? firstOf(MyMoney money) {
    if (money.problem case final source?) return SourcePage(source.kind);
    if (money.withLockedBill.firstOrNull case final card?) return AccountPage(card.name);
    if (money.openQuestions.firstOrNull case final question?) return SeenPage(question.id);
    if (money.lateToAsk.firstOrNull case final one?) return ExpectedPage(one.name);
    if (money.worthToCheck.firstOrNull case final one?) return InvestmentPage(one.name);
    if (money.cashToCount case final cash?) return AccountPage(cash.name);
    return money.setupLeft.isEmpty ? null : const FinishSetupPage();
  }

  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen> {
  /// Answered on an earlier visit. What is answered now stays in sight, with Undo.
  late final Set<String> _old;
  ChosenFilter _filter = ChosenFilter.all;

  /// Mostly the longest it gets, because it is shorter with each answer.
  String? _firstSubtitle;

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
    final setupLeft = money.setupLeft.length;
    final cards = <_Card>[
      for (final card in money.withLockedBill)
        _Card(About(accounts: {card.name}, day: card.lockedBillOn), _lockedBillCard(context, card)),
      for (final question in shown)
        _Card(About.question(money, question), _questionCard(context, question), question: question),
      for (final one in money.lateToAsk)
        _Card(
          About(accounts: {one.into}, kind: EntryKind.income, amount: one.amount, day: one.when?.day),
          _lateCard(context, one, money.today),
        ),
      for (final one in money.worthToCheck) _Card(const About(), _worthCard(context, one)),
      if (money.cashToCount case final cash?) _Card(About(accounts: {cash.name}), _cashCard(context, cash)),
    ];
    final found = [...cards.where((card) => card.about.fits(_filter, money.today))];
    final toSwipe = [
      for (final card in found)
        if (card.question case final question? when !question.isAnswered) question.id,
    ];
    final subtitle = _subtitle(money, hasAnswered: shown.isNotEmpty);
    return DetailPage(
      title: 'Inbox',
      subtitle: subtitle,
      otherHeadings: [('Inbox', _firstSubtitle ??= subtitle)],
      // With one or two, tapping is just as quick.
      corner: toSwipe.length > 2
          ? SmallButton('Swipe', icon: AppIcon.swipe, onTap: () => openPage(context, SwipePage(toSwipe)))
          : null,
      children: [
        if (setupLeft > 0) _setupCard(context, setupLeft),
        if (cards.length > 2 || _filter.filter != null)
          FilterBar(
            chosen: _filter,
            waiting: [
              for (final card in cards)
                if (!card.isAnswered) card.about,
            ],
            shown: [for (final card in cards) card.about],
            today: money.today,
            onChoose: (filter) => setState(() => _filter = filter),
          ),
        // It stops everything else, so no filter hides it.
        if (money.problem case final source?) _sourceCard(context, source),
        for (final card in found) card.child,
        if (found.isEmpty && _filter.filter != null)
          _nothingFound()
        else if (found.isEmpty && money.problem == null)
          _AllClear(isSetUp: setupLeft == 0),
      ],
    );
  }

  String _subtitle(MyMoney money, {required bool hasAnswered}) {
    final count = money.waitingInInbox;
    if (count == 0) return hasAnswered ? 'All answered' : 'Nothing needs your answer';
    final waiting = money.waitingText;
    if (waiting.isNotEmpty) return '$count to confirm. $waiting isn’t in your totals yet.';
    final areAllCounted = money.openQuestions.length == count;
    return areAllCounted ? '$count to confirm. Already in your totals.' : '$count to confirm.';
  }

  /// One slim line, apart from the daily questions. It is gone when everything is done.
  Widget _setupCard(BuildContext context, int left) => ListCard(
    isOpen: Beside.isOpen(context, const FinishSetupPage()),
    children: [
      ListRow(
        icon: AppIcon.list,
        name: 'Finish setting up',
        detail: '${thingsLeft(left)}, once only',
        hasLine: false,
        hasArrow: true,
        onTap: () => openPage(context, const FinishSetupPage()),
      ),
    ],
  );

  Widget _nothingFound() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 12,
    children: [
      const CardHeading('Nothing like that is waiting'),
      BigButton('Show all', onTap: () => setState(() => _filter = ChosenFilter.all)),
    ],
  );

  Widget _questionCard(BuildContext context, Question question) => QuestionCard(
    key: ValueKey(question.id),
    title: question.title,
    detail: question.detail,
    done: question.given?.answer.done,
    isOpen: Beside.isOpen(context, SeenPage(question.id)),
    openLabel: 'See the messages',
    onOpen: () => showSeen(context, question),
    onUndo: () => takeBack(context, question),
    buttons: [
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
      isOpen: Beside.isOpen(context, SourcePage(source.kind)),
      openLabel: 'See details',
      onOpen: open,
      buttons: [SmallButton(source.kind == SourceKind.gmail ? 'Reconnect' : 'Check it', onTap: open)],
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
      isOpen: Beside.isOpen(context, ExpectedPage(one.name)),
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
      isOpen: Beside.isOpen(context, InvestmentPage(one.name)),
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
      isOpen: Beside.isOpen(context, AccountPage(cash.name)),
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

/// A card in the list, and what a filter needs to know about it.
class _Card {
  const _Card(this.about, this.child, {this.question});

  final About about;
  final Widget child;

  /// Only questions can be swiped.
  final Question? question;

  bool get isAnswered => question?.isAnswered ?? false;
}

class _AllClear extends StatelessWidget {
  const _AllClear({required this.isSetUp});

  final bool isSetUp;

  @override
  Widget build(BuildContext context) => ListCard(
    children: [
      CardHeading(isSetUp ? 'You’re up to date' : 'Nothing to confirm'),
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
