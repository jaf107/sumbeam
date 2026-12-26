import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../shared/segments.dart';
import '../shared/tap_area.dart';
import 'home_choice.dart';
import 'home_numbers.dart';

/// Spent, Income or Both.
class ViewControl extends StatelessWidget {
  const ViewControl({super.key, required this.current, required this.onChoose});

  final MoneyView current;
  final ValueChanged<MoneyView> onChoose;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Segments(
      current: current,
      onChoose: onChoose,
      options: [
        Segment(MoneyView.spent, 'Spent', swatch: look.spending[1].color),
        Segment(MoneyView.income, 'Income', swatch: look.income[1].color),
        const Segment(MoneyView.both, 'Both'),
      ],
    );
  }
}

/// Which days, as buttons beside each other. A phone asks it in a sheet.
class PeriodControl extends StatelessWidget {
  const PeriodControl({super.key, required this.current, required this.onChoose});

  final Period current;
  final ValueChanged<Period> onChoose;

  @override
  Widget build(BuildContext context) => Segments(
    current: current,
    onChoose: onChoose,
    options: const [
      Segment(Period.sevenDays, '7 days'),
      Segment(Period.thirtyDays, '30 days'),
      Segment(Period.month, 'This month'),
    ],
  );
}

/// What the number is, the number, and how it compares. The title is also the button that changes the days.
///
/// The space above and below belongs to the two buttons, so they are easy to hit without looking large.
class SpendingTitle extends StatelessWidget {
  const SpendingTitle({
    super.key,
    required this.numbers,
    required this.onChoosePeriod,
    required this.onBack,
    required this.onMonths,
  });

  final HomeNumbers numbers;

  /// Null where the periods have buttons of their own.
  final VoidCallback? onChoosePeriod;
  final VoidCallback onBack;
  final VoidCallback onMonths;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final isFiltered = numbers.choice.filters.isNotEmpty;
    return Row(
      children: [
        if (isFiltered)
          TapArea(
            onTap: onBack,
            label: numbers.choice.filters.length > 1 ? 'Back one step' : 'Show everything',
            child: SizedBox.square(
              dimension: 44,
              child: Align(
                alignment: Alignment.centerLeft,
                child: LineIcon(AppIcon.left, size: 22, color: look.ink, thickness: 2),
              ),
            ),
          ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (onChoosePeriod case final onChoosePeriod?)
                TapArea(
                  onTap: onChoosePeriod,
                  label: '${numbers.title}, change the period',
                  child: Padding(
                    padding: const EdgeInsets.only(top: 23),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 4,
                      children: [
                        Flexible(child: Words(numbers.title, color: look.quietInk)),
                        LineIcon(AppIcon.down, size: 16, color: look.quietInk, thickness: 2),
                      ],
                    ),
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.only(top: 20),
                  child: Words(numbers.title, color: look.quietInk),
                ),
              SizedBox(
                width: double.infinity,
                // Side by side, or below each other when they don't fit.
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 8,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Semantics(
                        header: true,
                        child: ShrinkToFit(child: Words(numbers.totalText, size: WordSize.title, heavy: true)),
                      ),
                    ),
                    if (!isFiltered)
                      TapArea(
                        onTap: onMonths,
                        label: '${numbers.comparison}. See other months',
                        child: Padding(
                          padding: const EdgeInsets.only(top: 8, bottom: 18),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            spacing: 2,
                            children: [
                              Flexible(
                                child: Words(numbers.comparison, size: WordSize.small, color: look.quietInk),
                              ),
                              LineIcon(AppIcon.right, size: 14, color: look.quietInk, thickness: 2),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
