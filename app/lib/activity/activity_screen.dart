import 'package:flutter/widgets.dart';

import '../entries/add_entry.dart';
import '../entries/ask.dart';
import '../entries/entry_page.dart';
import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/changes.dart';
import '../money/entry.dart';
import '../money/loans.dart';
import '../money/money_store.dart';
import '../money/my_money.dart';
import '../money/taka.dart';
import '../shared/big_button.dart';
import '../shared/bottom_bar.dart';
import '../shared/open_page.dart';
import '../shared/room.dart';
import '../shared/scroll_page.dart';
import '../shared/search_field.dart';
import '../shared/segments.dart';
import '../shared/small_button.dart';
import '../shared/small_parts.dart';
import '../shared/split_page.dart';
import '../money/trips.dart';
import 'activity_days.dart';
import 'day_card.dart';
import 'label_page.dart';
import 'label_payments_page.dart';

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

  /// The ids of the ticked entries while several are picked, and null otherwise.
  Set<String>? _picked;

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
    final page = ScrollPage(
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
            child: DayCard(
              day: days[i],
              today: money.today,
              choice: choice,
              picked: _picked,
              onTick: (entry) =>
                  setState(() => _picked!.contains(entry.id) ? _picked!.remove(entry.id) : _picked!.add(entry.id)),
            ),
          ),
        ),
        // Room for the bar, so the last entry can still be ticked.
        if (_picked != null) const SliverToBoxAdapter(child: SizedBox(height: 120)),
      ],
    );
    final picked = _picked;
    if (picked == null) return page;
    return Stack(
      children: [
        Positioned.fill(child: page),
        Positioned(left: 0, right: 0, bottom: _barSpace(context), child: _pickedBar(money, picked)),
      ],
    );
  }

  /// Above the bottom bar, where the notices show. A notice only comes once the picking is done.
  double _barSpace(BuildContext context) => Room.of(context).isWide
      ? MediaQuery.paddingOf(context).bottom + 24
      : BottomBar.spaceBelow(context) + BottomBar.height + 12;

  Widget _pickedBar(MyMoney money, Set<String> picked) {
    final look = Look.of(context);
    final entries = [...money.entries.where((e) => picked.contains(e.id))];
    final spent = entries.where((e) => e.kind == EntryKind.spent && e.loan == null).fold(0, (sum, e) => sum + e.amount);
    final count = '${entries.length} picked${spent > 0 ? ', ${showTaka(spent)}' : ''}';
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
                Semantics(liveRegion: true, child: Words(count, color: look.quietInk)),
                Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      child: SmallButton(
                        'Category',
                        icon: AppIcon.tag,
                        isMain: true,
                        onTap: () {
                          if (entries.isNotEmpty) _giveCategory(entries);
                        },
                      ),
                    ),
                    Expanded(
                      child: SmallButton(
                        'Label',
                        icon: AppIcon.tag,
                        onTap: () {
                          if (entries.isEmpty) return;
                          askLabel(context, [...picked], onDone: () => setState(() => _picked = null));
                        },
                      ),
                    ),
                  ],
                ),
                Row(
                  spacing: 8,
                  children: [
                    for (final (name, loan, icon) in const [
                      ('Lent', Loan.lent, AppIcon.people),
                      ('Borrowed', Loan.borrowed, AppIcon.person),
                    ])
                      Expanded(
                        child: SmallButton(name, icon: icon, onTap: () => _markLoan(entries, loan)),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Money out becomes lent and money in borrowed. The others stay as they were.
  void _markLoan(List<Entry> entries, Loan loan) {
    final isLent = loan == Loan.lent;
    final fits = entries.where((e) => e.kind == (isLent ? EntryKind.spent : EntryKind.income)).length;
    if (fits == 0) return;
    final store = MoneyScope.read(context);
    final word = isLent ? 'lent' : 'borrowed';
    store.change(store.now.withLoanFor(entries, loan), notice: fits == 1 ? '1 entry $word' : '$fits entries $word');
    setState(() => _picked = null);
  }

  void _giveCategory(List<Entry> entries) => askCategory(
    context,
    title: entries.length == 1 ? 'Category' : 'Category for ${entries.length}',
    onChoose: (category) {
      final store = MoneyScope.read(context);
      final count = entries.where((e) => e.kind == EntryKind.spent).length;
      store.change(
        store.now.withCategoryFor(entries, category),
        notice: count == 1 ? '1 entry in $category' : '$count entries in $category',
      );
      setState(() => _picked = null);
    },
  );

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
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: Semantics(
                    liveRegion: choice.isSearching,
                    child: Words(_found(days, isSearching: choice.isSearching), color: quiet),
                  ),
                ),
                if (money.foreignCurrencies.isNotEmpty && _picked == null)
                  SquareButton(
                    icon: AppIcon.tag,
                    label: 'Label payments',
                    onTap: () => openPage(context, const LabelPaymentsPage()),
                  ),
                SmallButton(
                  _picked == null ? 'Select' : 'Done',
                  icon: _picked == null ? AppIcon.check : AppIcon.close,
                  onTap: () => setState(() => _picked = _picked == null ? {} : null),
                ),
              ],
            ),
          ),
        // A label the search names, such as a trip, opens its own page.
        for (final label in money.usedLabels)
          if (choice.isSearching && label.toLowerCase().contains(_search.text.trim().toLowerCase()))
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: ListCard(
                children: [
                  ListRow(
                    icon: money.settings.ownIcons[label] ?? AppIcon.tag,
                    name: label,
                    detail: 'Label',
                    amount: showTaka(money.labelTotal(label)),
                    hasArrow: true,
                    hasLine: false,
                    isOpen: Beside.isOpen(context, LabelPage(label)),
                    onTap: () => openPage(context, LabelPage(label)),
                  ),
                ],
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
