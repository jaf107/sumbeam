import 'package:flutter/widgets.dart';

import '../entries/add_entry.dart';
import '../entries/entry_page.dart';
import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/entry.dart';
import '../money/money_store.dart';
import '../money/my_money.dart';
import '../money/taka.dart';
import '../shared/big_button.dart';
import '../shared/open_page.dart';
import '../shared/room.dart';
import '../shared/scroll_page.dart';
import '../shared/search_field.dart';
import '../shared/segments.dart';
import '../shared/small_parts.dart';
import 'activity_days.dart';
import 'day_card.dart';

/// Every entry, one card per day, with a search and a filter.
class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key, this.start = const ActivityChoice()});

  /// What to show at first, such as one shop when the person came from its tile on Home.
  final ActivityChoice start;

  /// The newest entry, which is open beside the list at first.
  static Widget? firstOf(MyMoney money, ActivityChoice choice) {
    final newest = daysFor(money, choice).firstOrNull?.entries.first;
    return newest == null ? null : EntryPage(newest.id);
  }

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  late EntryKind? _kind = widget.start.kind;
  late final _search = TextEditingController(text: widget.start.search);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final choice = ActivityChoice(kind: _kind, search: _search.text);
    final money = MoneyScope.of(context).now;
    final days = daysFor(money, choice);
    final buttons = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        if (!Room.of(context).isWide)
          SquareButton(icon: AppIcon.chart, label: 'Look back at other months', onTap: () => openMonths(context)),
        PageButtons(data: money),
      ],
    );
    return ScrollPage(
      title: 'Activity',
      buttons: buttons,
      slivers: [
        SliverToBoxAdapter(child: _top(money, buttons, choice, days)),
        if (days.isEmpty) SliverToBoxAdapter(child: _nothing(money, choice)),
        // Builds a card only when it scrolls into sight, so years of entries stay quick.
        SliverList.builder(
          itemCount: days.length,
          itemBuilder: (context, i) => Padding(
            padding: const EdgeInsets.only(top: 12),
            child: DayCard(day: days[i], today: money.today, choice: choice),
          ),
        ),
      ],
    );
  }

  Widget _top(MyMoney money, Widget buttons, ActivityChoice choice, List<ActivityDay> days) {
    final quiet = Look.of(context).quietInk;
    final waiting = money.waitingText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Expanded(
              child: Padding(
                // Level with the buttons, which a wide screen doesn't have.
                padding: EdgeInsets.only(top: Room.of(context).isWide ? 0 : 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Semantics(
                      header: true,
                      child: const ShrinkToFit(child: Words('Activity', size: WordSize.title, heavy: true)),
                    ),
                    if (waiting.isNotEmpty) Paragraph('$waiting waiting in Inbox, not counted yet', color: quiet),
                  ],
                ),
              ),
            ),
            buttons,
          ],
        ),
        const SizedBox(height: 14),
        SearchField(
          controller: _search,
          label: 'Search entries',
          hint: 'Shop, category or account',
          onChanged: () => setState(() {}),
        ),
        const SizedBox(height: 10),
        Segments(
          current: _kind,
          onChoose: (kind) => setState(() => _kind = kind),
          options: const [
            Segment(null, 'All'),
            Segment(EntryKind.spent, 'Spent'),
            Segment(EntryKind.income, 'Income'),
            Segment(EntryKind.moved, 'Moved'),
          ],
        ),
        // Always there, or the cards would move down with the first letter.
        if (days.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            // Read out as it changes, since the cards below are out of a screen reader's sight.
            child: Semantics(
              liveRegion: choice.isSearching,
              child: Words(_found(days, isSearching: choice.isSearching), color: quiet),
            ),
          ),
      ],
    );
  }

  String _found(List<ActivityDay> days, {required bool isSearching}) {
    final count = days.fold(0, (sum, day) => sum + day.entries.length);
    final spent = days.fold(0, (sum, day) => sum + day.spent);
    return '$count ${count == 1 ? 'entry' : 'entries'}${isSearching && spent > 0 ? ', ${showTaka(spent)} spent' : ''}';
  }

  Widget _nothing(MyMoney money, ActivityChoice choice) {
    final (title, text) = switch (choice) {
      _ when money.entries.isEmpty => (
        'No entries yet',
        'New bank emails and bKash messages show up here by themselves. You can also add one yourself.',
      ),
      ActivityChoice(isSearching: true) => ('Nothing found', 'Try a shop, a category, an account, a day or an amount.'),
      _ => ('Nothing here', 'There are no entries of this kind yet.'),
    };
    final canClear = choice.isSearching && money.entries.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Semantics(header: true, child: Words(title, size: WordSize.heading, heavy: true)),
          Paragraph(text, color: Look.of(context).quietInk),
          const SizedBox(height: 4),
          if (canClear)
            BigButton('Clear search', isMain: false, onTap: _clear)
          else
            BigButton('Add an entry', onTap: () => openFullPage(context, const AddEntry())),
        ],
      ),
    );
  }

  void _clear() => setState(() {
    _search.clear();
    _kind = null;
  });
}
