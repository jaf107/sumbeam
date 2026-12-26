import 'dart:ui';

import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/taka.dart';
import '../shared/bottom_bar.dart';
import '../shared/choice_sheet.dart';
import '../shared/small_parts.dart';
import 'category_tiles.dart';
import 'day_bars.dart';
import 'home_cards.dart';
import 'home_choice.dart';
import 'home_data.dart';
import 'home_numbers.dart';
import 'places.dart';
import 'spending_header.dart';
import 'you_have.dart';

/// The first screen: what you have, what you spent, what is coming, and the latest entries.
///
/// It only remembers what the person chose to look at. `HomeNumbers` turns that into numbers, and the widgets draw them.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.data, required this.onOpen, required this.onSeeActivity});

  final HomeData data;

  /// Opens another screen by its name.
  final ValueChanged<String> onOpen;
  final VoidCallback onSeeActivity;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  HomeChoice _choice = const HomeChoice();
  bool _isScrolled = false;

  void _choose(HomeChoice choice) => setState(() => _choice = choice);

  @override
  Widget build(BuildContext context) {
    final numbers = HomeNumbers(widget.data, _choice);
    final problem = widget.data.problem;
    return PopScope(
      // Android's back button first undoes the taps on days and tiles.
      canPop: _choice.filters.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _choose(_choice.oneStepBack());
      },
      child: Stack(
        children: [
          NotificationListener<ScrollNotification>(
            onNotification: (scroll) {
              final isScrolled = scroll.metrics.pixels > 44;
              if (isScrolled != _isScrolled) setState(() => _isScrolled = isScrolled);
              return false;
            },
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20, pageTop(context) - 12, 20, pageBottom(context)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 26,
                children: [
                  YouHave(data: widget.data, buttons: _buttons(), onOpen: widget.onOpen),
                  if (problem != null) ProblemStrip(problem: problem, onTap: () => widget.onOpen(problem)),
                  _spending(numbers),
                  if (widget.data.comingUp.isNotEmpty) ComingUpCard(data: widget.data, onOpen: widget.onOpen),
                  if (numbers.entries.isNotEmpty)
                    LatestCard(numbers: numbers, onOpen: widget.onOpen, onSeeAll: widget.onSeeActivity),
                ],
              ),
            ),
          ),
          if (_isScrolled) _TopLine(total: totalHave(widget.data.accounts), buttons: _buttons()),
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

  Widget _buttons() {
    final waiting = widget.data.waitingInInbox;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        if (waiting > 0)
          SquareButton(
            icon: AppIcon.inbox,
            label: 'Inbox, $waiting waiting',
            count: waiting,
            onTap: () => widget.onOpen('Inbox'),
          ),
        SquareButton(icon: AppIcon.person, label: 'Settings and your account', onTap: () => widget.onOpen('Settings')),
      ],
    );
  }
}

/// Keeps the total and the buttons in reach once the top has scrolled away.
class _TopLine extends StatelessWidget {
  const _TopLine({required this.total, required this.buttons});

  final int total;
  final Widget buttons;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final line = Container(
      padding: EdgeInsets.fromLTRB(20, pageTop(context) - 10, 20, 8),
      decoration: BoxDecoration(
        color: look.topBar,
        border: Border(
          bottom: BorderSide(color: look.outline ?? look.line, width: look.outline == null ? 1 : 2),
        ),
      ),
      child: Row(
        children: [
          Expanded(child: Words(showTaka(total), size: WordSize.sheet, heavy: true)),
          buttons,
        ],
      ),
    );
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: look.barIsGlass
          ? ClipRect(
              child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14), child: line),
            )
          : line,
    );
  }
}
