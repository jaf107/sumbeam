import 'package:flutter/widgets.dart';

import '../activity/activity_days.dart';
import '../look/icons.dart';
import '../money/money_store.dart';
import '../money/my_money.dart';
import '../money/setup_left.dart';
import '../money/taka.dart';
import '../settings/source_page.dart';
import '../setup/finish_setup_page.dart';
import '../shared/bottom_bar.dart';
import '../shared/choice_sheet.dart';
import '../shared/open_page.dart';
import '../shared/room.dart';
import '../shared/scroll_page.dart';
import 'category_tiles.dart';
import 'day_bars.dart';
import 'home_cards.dart';
import 'home_choice.dart';
import 'home_columns.dart';
import 'home_numbers.dart';
import 'spending_header.dart';
import 'you_have.dart';

/// The first screen: what you have, what you spent, what is coming, and the latest entries.
///
/// It only remembers what the person chose to look at. `HomeNumbers` turns that into numbers, and the widgets draw them.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  HomeChoice _choice = const HomeChoice();

  void _choose(HomeChoice choice) => setState(() => _choice = choice);

  @override
  Widget build(BuildContext context) {
    final money = MoneyScope.of(context).now;
    final numbers = HomeNumbers(money, _choice);
    final buttons = PageButtons(data: money);
    final room = Room.of(context);
    return PopScope(
      // Android's back button first undoes the taps on days and tiles.
      canPop: _choice.filters.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _choose(_choice.oneStepBack());
      },
      child: ScrollPage(
        title: showTaka(money.have),
        buttons: buttons,
        sides: room == Room.computer ? 42 : null,
        slivers: [
          SliverToBoxAdapter(
            child: room.isWide
                ? HomeColumns(
                    main: [
                      YouHave(data: money, buttons: buttons, isAlwaysOpen: true),
                      ?_problem(money),
                      _wideSpending(numbers),
                    ],
                    beside: _cards(money, numbers, rows: 5),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 26,
                    children: [
                      YouHave(data: money, buttons: buttons),
                      ?_problem(money),
                      _spending(numbers),
                      ..._cards(money, numbers, rows: 3),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget? _problem(MyMoney money) => switch (money.problem) {
    null when money.setupLeft.isNotEmpty => ProblemStrip(
      problem: 'Finish setting up, ${money.setupLeft.length} left',
      onTap: () => openPage(context, const FinishSetupPage()),
    ),
    final source? => ProblemStrip(problem: source.problem, onTap: () => openPage(context, SourcePage(source.kind))),
    null => null,
  };

  /// The entries of what is picked come first, since that is what the person is looking at. Always in this order, so
  /// nothing moves when a day is picked.
  List<Widget> _cards(MyMoney money, HomeNumbers numbers, {required int rows}) => [
    if (money.entries.isNotEmpty) LatestCard(numbers: numbers, rows: rows, onSeeAll: _seeAll),
    if (ComingUpCard.hasAnything(money)) ComingUpCard(data: money, rows: rows),
  ];

  Widget _spending(HomeNumbers numbers) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ViewControl(current: _choice.view, onChoose: _look),
      _title(numbers, onChoosePeriod: _askPeriod),
      const SizedBox(height: 6),
      DayBars(numbers: numbers, onPick: _pickDay),
      const SizedBox(height: 16),
      _tiles(numbers, height: 184),
    ],
  );

  /// What to show and which days are both always in sight, and the chart is higher.
  Widget _wideSpending(HomeNumbers numbers) {
    final isLow = MediaQuery.sizeOf(context).height < 850;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, space) {
            final controls = [
              ViewControl(current: _choice.view, onChoose: _look),
              PeriodControl(current: _choice.period, onChoose: (period) => _choose(_choice.withPeriod(period))),
            ];
            return space.maxWidth < 560
                ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: controls)
                : Row(spacing: 16, children: [for (final control in controls) Expanded(child: control)]);
          },
        ),
        _title(numbers),
        const SizedBox(height: 6),
        DayBars(numbers: numbers, scale: isLow ? 1.4 : 1.7, onPick: _pickDay),
        const SizedBox(height: 16),
        _tiles(numbers, height: isLow ? 216 : 236),
      ],
    );
  }

  Widget _title(HomeNumbers numbers, {VoidCallback? onChoosePeriod}) => SpendingTitle(
    numbers: numbers,
    onChoosePeriod: onChoosePeriod,
    onBack: () => _choose(_choice.oneStepBack()),
    onMonths: () => openMonths(context),
  );

  Widget _tiles(HomeNumbers numbers, {required double height}) => CategoryTiles(
    numbers: numbers,
    height: height,
    onFilter: (filter) => _choose(_choice.withFilter(filter)),
    onView: (view) => _choose(HomeChoice(view: view, period: _choice.period)),
  );

  void _look(MoneyView view) => _choose(_choice.withView(view));

  void _pickDay(DateTime day) => _choose(_choice.onDay(day));

  /// Activity then shows the same entries.
  void _seeAll() => TabScope.of(context).goTo(AppTab.activity, activity: ActivityChoice.fromHome(_choice));

  void _askPeriod() => showChoices(
    context,
    title: 'Which days?',
    choices: [
      for (final period in Period.values)
        SheetChoice(
          name: periodName(period),
          icon: AppIcon.calendar,
          isChosen: _choice.period == period,
          onTap: () => _choose(_choice.withPeriod(period)),
        ),
      SheetChoice(name: 'Other months', icon: AppIcon.chart, onTap: () => openMonths(context)),
    ],
  );
}
