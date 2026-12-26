import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../money/taka.dart';
import '../shared/choice_sheet.dart';
import '../shared/scroll_page.dart';
import 'category_tiles.dart';
import 'day_bars.dart';
import 'home_cards.dart';
import 'home_choice.dart';
import '../money/my_money.dart';
import 'home_numbers.dart';
import 'places.dart';
import 'spending_header.dart';
import 'you_have.dart';

/// The first screen: what you have, what you spent, what is coming, and the latest entries.
///
/// It only remembers what the person chose to look at. `HomeNumbers` turns that into numbers, and the widgets draw them.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.data, required this.onOpen, required this.onSeeActivity});

  final MyMoney data;

  /// Opens another screen by its name.
  final ValueChanged<String> onOpen;

  /// Hands over what the person was looking at, so Activity can show the same entries.
  final ValueChanged<HomeChoice> onSeeActivity;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  HomeChoice _choice = const HomeChoice();

  void _choose(HomeChoice choice) => setState(() => _choice = choice);

  @override
  Widget build(BuildContext context) {
    final numbers = HomeNumbers(widget.data, _choice);
    final problem = widget.data.problem;
    final buttons = PageButtons(data: widget.data, onOpen: widget.onOpen);
    return PopScope(
      // Android's back button first undoes the taps on days and tiles.
      canPop: _choice.filters.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _choose(_choice.oneStepBack());
      },
      child: ScrollPage(
        title: showTaka(totalHave(widget.data.accounts)),
        buttons: buttons,
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 26,
              children: [
                YouHave(data: widget.data, buttons: buttons, onOpen: widget.onOpen),
                if (problem != null) ProblemStrip(problem: problem, onTap: () => widget.onOpen(problem)),
                _spending(numbers),
                if (widget.data.comingUp.isNotEmpty) ComingUpCard(data: widget.data, onOpen: widget.onOpen),
                if (numbers.entries.isNotEmpty)
                  LatestCard(numbers: numbers, onOpen: widget.onOpen, onSeeAll: () => widget.onSeeActivity(_choice)),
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
        onMonths: () => widget.onOpen('Other months'),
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
      SheetChoice(name: 'Other months', icon: AppIcon.chart, onTap: () => widget.onOpen('Other months')),
    ],
  );
}
