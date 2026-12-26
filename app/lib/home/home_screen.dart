import 'package:flutter/widgets.dart';

import '../activity/activity_days.dart';
import '../look/icons.dart';
import '../money/money_store.dart';
import '../money/taka.dart';
import '../settings/source_page.dart';
import '../shared/bottom_bar.dart';
import '../shared/choice_sheet.dart';
import '../shared/not_built_yet.dart';
import '../shared/open_page.dart';
import '../shared/scroll_page.dart';
import 'category_tiles.dart';
import 'day_bars.dart';
import 'home_cards.dart';
import 'home_choice.dart';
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
    final problem = money.problem;
    final buttons = PageButtons(data: money);
    return PopScope(
      // Android's back button first undoes the taps on days and tiles.
      canPop: _choice.filters.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _choose(_choice.oneStepBack());
      },
      child: ScrollPage(
        title: showTaka(money.have),
        buttons: buttons,
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 26,
              children: [
                YouHave(data: money, buttons: buttons),
                if (problem != null)
                  ProblemStrip(problem: problem.problem, onTap: () => openPage(context, SourcePage(problem.kind))),
                _spending(numbers),
                if (ComingUpCard.hasAnything(money)) ComingUpCard(data: money),
                if (numbers.entries.isNotEmpty) LatestCard(numbers: numbers, onSeeAll: _seeAll),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _spending(HomeNumbers numbers) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ViewControl(current: _choice.view, onChoose: (view) => _choose(_choice.withView(view))),
      SpendingTitle(
        numbers: numbers,
        onChoosePeriod: _askPeriod,
        onBack: () => _choose(_choice.oneStepBack()),
        onMonths: () => openPage(context, const NotBuiltYet('Other months')),
      ),
      const SizedBox(height: 6),
      DayBars(numbers: numbers, onPick: (day) => _choose(_choice.onDay(day))),
      const SizedBox(height: 16),
      CategoryTiles(
        numbers: numbers,
        onFilter: (filter) => _choose(_choice.withFilter(filter)),
        onView: (view) => _choose(HomeChoice(view: view, period: _choice.period)),
      ),
    ],
  );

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
      SheetChoice(
        name: 'Other months',
        icon: AppIcon.chart,
        onTap: () => openPage(context, const NotBuiltYet('Other months')),
      ),
    ],
  );
}
