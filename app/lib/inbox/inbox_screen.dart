import 'package:flutter/widgets.dart';

import '../accounts/account_page.dart';
import '../accounts/correct_amount.dart';
import '../accounts/investment_page.dart';
import '../accounts/locked_bill.dart';
import '../coming_up/arrived.dart';
import '../coming_up/expected_page.dart';
import '../entries/ask.dart';
import '../look/icons.dart';
import '../look/look.dart';
import '../look/service_logo.dart';
import '../look/tone.dart';
import '../look/words.dart';
import '../money/account.dart';
import '../money/changes.dart';
import '../money/coming_up.dart';
import '../money/days.dart';
import '../money/entry.dart';
import '../money/expected.dart';
import '../money/investment.dart';
import '../money/money_store.dart';
import '../money/my_money.dart';
import '../money/plan_changes.dart';
import '../money/question.dart';
import '../money/quiet.dart';
import '../money/setup_left.dart';
import '../money/source.dart';
import '../money/taka.dart';
import '../server/server_scope.dart';
import '../settings/source_page.dart';
import '../setup/finish_setup_page.dart';
import '../shared/big_button.dart';
import '../shared/bottom_bar.dart';
import '../shared/room.dart';
import '../shared/same_height.dart';
import '../shared/small_button.dart';
import '../shared/tap_area.dart';
import '../shared/detail_page.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';
import '../shared/split_page.dart';
import '../activity/label_payments_page.dart';
import '../money/trips.dart';
import 'about.dart';
import 'backup_card.dart';
import 'filter_bar.dart';
import 'give_answer.dart';
import 'guest_card.dart';
import 'question_page.dart';
import 'quiet_page.dart';
import 'todo_card.dart';

/// Everything that waits for an answer. What is only set up once is behind a line of its own at the top.
class InboxScreen extends StatefulWidget {
  const InboxScreen({super.key});

  /// What is behind the first card, which is open beside the list at first. The order is the one in `build`.
  static Widget? firstOf(MyMoney money) {
    if (money.problem case final source?) return SourcePage(source.kind);
    if (money.quietSources(money.today).firstOrNull case final quiet?) return QuietPage(quiet.id);
    if (money.withLockedBill.firstOrNull case final card?) return AccountPage(card.name);
    if (money.openQuestions.firstOrNull case final question?) {
      return QuestionPage(question.id, all: [for (final q in money.openQuestions) q.id]);
    }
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

  /// Until it is known, nothing asks for a backup.
  var _isSyncing = true;

  /// The ids of the ticked questions while several are chosen, and null otherwise.
  Set<String>? _chosen;

  @override
  void initState() {
    super.initState();
    final questions = MoneyScope.read(context).now.questions;
    _old = {...questions.where((q) => q.isAnswered).map((q) => q.id)};
    ServerScope.of(context).isSyncing().then((isSyncing) {
      if (mounted && !isSyncing) setState(() => _isSyncing = false);
    }, onError: (_) {});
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
    final waiting = [
      for (final question in open)
        if (About.question(money, question).fits(_filter, money.today)) question.id,
    ];
    final setupLeft = money.setupLeft.length;
    final cards = <_Card>[
      for (final quiet in money.quietSources(money.today))
        _Card(About(accounts: {quiet.account.name}, day: quiet.last), _quietCard(context, quiet)),
      for (final card in money.withLockedBill)
        _Card(About(accounts: {card.name}, day: card.lockedBillOn), _lockedBillCard(context, card)),
      for (final question in shown)
        _Card(About.question(money, question), _questionCard(context, question, waiting), question: question),
      for (final one in money.lateToAsk)
        _Card(
          About(accounts: {one.into}, kind: EntryKind.income, amount: one.amount, day: one.when?.day),
          _lateCard(context, one, money.today),
        ),
      for (final one in money.worthToCheck) _Card(const About(), _worthCard(context, one)),
      if (money.tripToAsk case final trip?) _Card(const About(), _tripCard(context, trip)),
      if (money.cashToCount case final cash?) _Card(About(accounts: {cash.name}), _cashCard(context, cash)),
      if (backupCard(context, money, isSyncing: _isSyncing, onAnswered: () => setState(() {})) case final card?)
        _Card(const About(), card),
      if (guestCard(context, money, onAnswered: () => setState(() {})) case final card?) _Card(const About(), card),
    ];
    final found = [...cards.where((card) => card.about.fits(_filter, money.today))];
    final count = money.waitingInInbox;
    final hasFilters = cards.length > 2 || _filter.filter != null;
    final canChoose = hasFilters && waiting.length > 1;
    final chosen = _chosen;
    final page = DetailPage(
      title: 'Inbox',
      // As high when Choose comes or goes, so the cards stay where they are.
      corner: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            if (canChoose || chosen != null)
              SmallButton(
                chosen == null ? 'Choose' : 'Done',
                onTap: () => setState(() => _chosen = chosen == null ? {} : null),
              ),
            if (count > 0)
              Semantics(container: true, label: '$count to answer', excludeSemantics: true, child: CountBadge(count)),
          ],
        ),
      ),
      children: [
        if (setupLeft > 0) _setupCard(context, setupLeft),
        // While choosing, "Choose all" takes the place of the filters, so the cards stay where they are.
        if (hasFilters)
          SameHeight(
            index: chosen == null ? 0 : 1,
            children: [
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
              _chooseAll(chosen ?? const {}, waiting),
            ],
          ),
        // It stops everything else, so no filter hides it.
        if (money.problem case final source?) _sourceCard(context, source),
        for (final card in found) card.child,
        if (found.isEmpty && _filter.filter != null)
          _nothingFound()
        else if (found.isEmpty && money.problem == null)
          _AllClear(isSetUp: setupLeft == 0),
        // Room for the bar, so the last question can still be ticked.
        if (chosen != null) const SizedBox(height: 220),
      ],
    );
    if (chosen == null) return page;
    return Stack(
      children: [
        Positioned.fill(child: page),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          // A phone hides the bottom bar in the Inbox, so this one stands in its place, and no card shows below it.
          child: Room.of(context).isWide
              ? Padding(
                  padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 24),
                  child: _chosenBar(money, chosen),
                )
              : ColoredBox(
                  color: Look.of(context).page,
                  child: Padding(
                    padding: EdgeInsets.only(top: 12, bottom: BottomBar.spaceBelow(context)),
                    child: _chosenBar(money, chosen),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _chooseAll(Set<String> chosen, List<String> waiting) {
    final isAll = waiting.isNotEmpty && waiting.every(chosen.contains);
    return Align(
      alignment: Alignment.centerLeft,
      child: TapArea(
        onTap: () => setState(() => _chosen = isAll ? {} : {...waiting}),
        label: isAll ? 'Choose none' : 'Choose all ${waiting.length}',
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Align(
            widthFactor: 1,
            heightFactor: 1,
            child: Words(
              isAll ? 'Choose none' : 'Choose all ${waiting.length}',
              heavy: true,
              color: Look.of(context).main.color,
            ),
          ),
        ),
      ),
    );
  }

  /// How many are chosen, the answers that fit every one of them, and Later.
  Widget _chosenBar(MyMoney money, Set<String> chosen) {
    final look = Look.of(context);
    final questions = [...money.openQuestions.where((q) => chosen.contains(q.id))];
    final shared = sharedAnswers(questions);
    final buttons = [
      for (final answer in shared)
        TodoButton(
          answer.name,
          icon: answer.icon,
          tone: answer.tone,
          onTap: () => giveSameAnswer(context, questions, answer, onSaved: () => setState(() => _chosen = null)),
        ),
      TodoButton('Later', icon: AppIcon.clock, onTap: () => setState(() => _chosen = {})),
    ];
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: look.card,
              borderRadius: BorderRadius.circular(look.corner),
              border: Border.all(color: look.line, width: 1.5),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                Semantics(liveRegion: true, child: Words('${questions.length} chosen', color: look.quietInk)),
                if (questions.isNotEmpty && shared.isEmpty)
                  TapArea(
                    onTap: () => _open(context, QuestionPage(questions.first.id, all: [...questions.map((q) => q.id)])),
                    label: 'No answer fits all. Open them one by one.',
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 44),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Paragraph('No answer fits all. Open them one by one.', color: look.ink),
                      ),
                    ),
                  )
                else if (questions.isNotEmpty) ...[
                  if (hasLargeText(context))
                    ...buttons
                  else
                    for (var i = 0; i < buttons.length; i += 3)
                      Row(
                        spacing: 6,
                        children: [for (final button in buttons.skip(i).take(3)) Expanded(child: button)],
                      ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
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

  /// A phone gives the whole screen to a question, so the answers are large.
  static void _open(BuildContext context, Widget page) =>
      Beside.read(context) == null ? openFullPage(context, page) : openPage(context, page);

  /// [waiting] are the open questions in sight. They follow one after the other once one of them is open.
  Widget _questionCard(BuildContext context, Question question, List<String> waiting) {
    void open() => _open(context, QuestionPage(question.id, all: waiting));
    final answers = question.answers;
    final given = question.given?.answer;
    final chosen = _chosen;
    return TodoCard(
      key: ValueKey(question.id),
      isChosen: chosen == null || question.isAnswered ? null : chosen.contains(question.id),
      onChoose: () =>
          setState(() => chosen!.contains(question.id) ? chosen.remove(question.id) : chosen.add(question.id)),
      icon: question.icon,
      tone: question.tone,
      title: question.short,
      account: question.account,
      detail: question.when,
      amount: question.amount,
      done: given?.done,
      isOpen: Beside.isOpen(context, QuestionPage(question.id)),
      openLabel: 'See more',
      onOpen: open,
      onUndo: () => takeBack(context, question),
      onLabel: given?.entryId == null ? null : () => askLabel(context, [given!.entryId!]),
      buttons: [
        for (final answer in answers.length > 3 ? answers.take(2) : answers)
          TodoButton(
            answer.name,
            icon: answer.icon,
            tone: answer.tone,
            onTap: () => giveAnswer(context, question, answer),
          ),
        if (answers.length > 3) TodoButton('More', icon: AppIcon.other, onTap: open),
      ],
    );
  }

  Widget _sourceCard(BuildContext context, Source source) {
    void open() => openPage(context, SourcePage(source.kind));
    final isGmail = source.kind == SourceKind.gmail;
    return TodoCard(
      icon: isGmail ? AppIcon.mail : AppIcon.message,
      logo: isGmail ? ServiceLogo.gmail : null,
      title: source.problem,
      detail: 'New entries don’t arrive',
      isOpen: Beside.isOpen(context, SourcePage(source.kind)),
      openLabel: 'See details',
      onOpen: open,
      buttons: [
        // The Android app can't reconnect Gmail; its page says where to.
        TodoButton(
          isGmail ? (mayConnectGmail ? 'Reconnect' : 'See how') : 'Check it',
          icon: AppIcon.link,
          tone: Tone.moved,
          onTap: open,
        ),
      ],
    );
  }

  /// A bank that writes often went quiet. Its setup may be broken.
  Widget _quietCard(BuildContext context, Quiet quiet) {
    final page = QuietPage(quiet.id);
    return TodoCard(
      icon: quiet.kind == SourceKind.sms ? AppIcon.message : AppIcon.mail,
      title: quiet.title,
      detail: quiet.usually,
      isOpen: Beside.isOpen(context, page),
      openLabel: 'See details',
      onOpen: () => openPage(context, page),
      buttons: [
        TodoButton('Check setup', icon: AppIcon.link, tone: Tone.moved, onTap: () => openPage(context, page)),
        TodoButton('Didn’t use it', icon: AppIcon.skip, onTap: () => answerQuiet(context, quiet, forGood: false)),
        TodoButton('Stop asking', icon: AppIcon.close, onTap: () => answerQuiet(context, quiet, forGood: true)),
      ],
    );
  }

  Widget _lockedBillCard(BuildContext context, Account card) {
    final store = MoneyScope.read(context);
    return TodoCard(
      icon: AppIcon.lock,
      title: 'How much is the bill?',
      account: card.name,
      detail: card.lockedBillOn!.shortName,
      openLabel: 'See why',
      onOpen: () => showWhyLocked(context, card),
      buttons: [
        TodoButton('Type it', icon: AppIcon.note, tone: Tone.spending, onTap: () => askForBill(context, card)),
        TodoButton(
          'Skip',
          icon: AppIcon.skip,
          onTap: () => store.change(store.now.withBillSkipped(card.name), notice: 'No reminder for this bill'),
        ),
      ],
    );
  }

  Widget _lateCard(BuildContext context, Expected one, DateTime today) {
    final store = MoneyScope.read(context);
    return TodoCard(
      icon: one.isSalary ? AppIcon.work : AppIcon.arrived,
      tone: Tone.income,
      title: one.isSalary ? 'Has your salary come?' : 'Has ${one.name} paid you?',
      account: one.into,
      detail: one.when!.inSentence(today),
      amount: one.amount == null ? '' : '~${showTaka(one.amount!)}',
      isOpen: Beside.isOpen(context, ExpectedPage(one.name)),
      openLabel: 'See details',
      onOpen: () => openPage(context, ExpectedPage(one.name)),
      buttons: [
        TodoButton(
          'Not yet',
          icon: AppIcon.clock,
          onTap: () => store.change(store.now.notYet(one), notice: 'Sumbeam asks again in a week'),
        ),
        TodoButton('It changed', icon: AppIcon.note, tone: Tone.income, onTap: () => askWhatHappened(context, one)),
      ],
    );
  }

  /// Payments in one foreign currency close together. "Label them" opens them, filled in. Only one that looks like a
  /// trip is asked about as a trip.
  Widget _tripCard(BuildContext context, Trip trip) {
    final store = MoneyScope.read(context);
    final page = LabelPaymentsPage(trip: trip);
    return TodoCard(
      icon: trip.looksLikeTrip ? AppIcon.plane : AppIcon.tag,
      title: trip.looksLikeTrip ? 'Were you on a trip?' : 'Do these go together?',
      detail: '${trip.payments.length} payments in ${currencyName(trip.currency)}, ${trip.dates}',
      amount: showTaka(trip.amount),
      isOpen: Beside.isOpen(context, page),
      openLabel: 'See the payments',
      onOpen: () => openPage(context, page),
      buttons: [
        TodoButton('Label them', icon: AppIcon.tag, tone: Tone.moved, onTap: () => openPage(context, page)),
        TodoButton(
          'No',
          icon: AppIcon.close,
          onTap: () => store.change(store.now.withNotTrip(trip), notice: 'Sumbeam won’t ask again'),
        ),
      ],
    );
  }

  Widget _worthCard(BuildContext context, Investment one) {
    final store = MoneyScope.read(context);
    final worth = showTaka(one.value);
    return TodoCard(
      icon: AppIcon.chart,
      title: 'What is ${one.name} worth?',
      detail: 'On ${one.checkedOn!.shortName}',
      amount: worth,
      isOpen: Beside.isOpen(context, InvestmentPage(one.name)),
      openLabel: 'Open investment',
      onOpen: () => openPage(context, InvestmentPage(one.name)),
      buttons: [
        TodoButton('Type it', icon: AppIcon.note, tone: Tone.moved, onTap: () => askWorth(context, one)),
        TodoButton(
          'Still the same',
          icon: AppIcon.same,
          onTap: () =>
              store.change(store.now.withInvestment(one.withWorth(one.value, store.now.today)), notice: 'Still $worth'),
        ),
      ],
    );
  }

  Widget _cashCard(BuildContext context, Account cash) {
    final store = MoneyScope.read(context);
    final amount = showTaka(cash.amount!);
    return TodoCard(
      icon: AppIcon.cash,
      title: 'Is this your cash?',
      detail: 'Counted ${cash.countedOn!.shortName}',
      amount: amount,
      isOpen: Beside.isOpen(context, AccountPage(cash.name)),
      openLabel: 'Open account',
      onOpen: () => openPage(context, AccountPage(cash.name)),
      buttons: [
        TodoButton(
          'Yes',
          icon: AppIcon.check,
          tone: Tone.moved,
          onTap: () => store.change(store.now.withAmount(cash.name, cash.amount!), notice: 'Counted today'),
        ),
        TodoButton('Different', icon: AppIcon.note, onTap: () => askForAmount(context, cash)),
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
