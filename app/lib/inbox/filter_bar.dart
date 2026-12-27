import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/money_store.dart';
import '../settings/settings.dart';
import '../shared/big_button.dart';
import '../shared/choice_sheet.dart';
import '../shared/room.dart';
import '../shared/tap_area.dart';
import 'about.dart';

/// The row of filters at the top of the Inbox. One is on at a time.
class FilterBar extends StatelessWidget {
  const FilterBar({
    super.key,
    required this.chosen,
    required this.waiting,
    required this.shown,
    required this.today,
    required this.onChoose,
  });

  final ChosenFilter chosen;

  /// What each open card is about. They are counted beside the filters' names.
  final List<About> waiting;

  /// The same for all cards in sight, just answered ones too. A filter that would find none of them stays away.
  final List<About> shown;
  final DateTime today;
  final ValueChanged<ChosenFilter> onChoose;

  @override
  Widget build(BuildContext context) {
    final own = MoneyScope.of(context).now.settings.inboxFilters;
    final filters = [
      for (final filter in InboxFilter.values)
        if (filter == chosen.filter || (own.contains(filter) && _findsAny(filter))) filter,
    ];
    final chips = [
      _Chip('All', isOn: chosen.filter == null, count: waiting.length, onTap: () => onChoose(ChosenFilter.all)),
      for (final filter in filters) _chip(context, filter),
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          // A mouse can't push them to the side, so on a wide screen all of them are in sight.
          child: Room.of(context).isWide
              ? Wrap(spacing: 8, children: chips)
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(spacing: 8, children: chips),
                ),
        ),
        TapArea(
          onTap: () => _chooseOwn(context),
          label: 'Choose your filters',
          child: SizedBox.square(
            dimension: 44,
            child: Center(child: LineIcon(AppIcon.gear, size: 22, color: Look.of(context).ink)),
          ),
        ),
      ],
    );
  }

  bool _findsAny(InboxFilter filter) => filter == InboxFilter.account
      ? shown.any((about) => about.accounts.isNotEmpty)
      : shown.any((about) => about.fits(ChosenFilter(filter), today));

  int _count(ChosenFilter filter) => waiting.where((about) => about.fits(filter, today)).length;

  Widget _chip(BuildContext context, InboxFilter filter) {
    final isOn = filter == chosen.filter;
    if (filter == InboxFilter.account) {
      return _Chip(
        chosen.account ?? filter.name,
        isOn: isOn,
        count: isOn ? _count(chosen) : 0,
        hasMore: true,
        onTap: () => _askAccount(context),
      );
    }
    final its = ChosenFilter(filter);
    return _Chip(filter.name, isOn: isOn, count: _count(its), onTap: () => onChoose(its));
  }

  void _askAccount(BuildContext context) {
    final money = MoneyScope.read(context).now;
    final names = {for (final about in shown) ...about.accounts};
    showChoices(
      context,
      title: 'Which account?',
      choices: [
        for (final name in names)
          SheetChoice(
            name: name,
            icon: money.accountCalled(name)?.kind.icon ?? AppIcon.wallet,
            account: money.accountCalled(name),
            isChosen: chosen.account == name,
            onTap: () => onChoose(ChosenFilter(InboxFilter.account, name)),
          ),
        if (chosen.account != null)
          SheetChoice(name: 'All accounts', icon: AppIcon.list, onTap: () => onChoose(ChosenFilter.all)),
      ],
    );
  }

  void _chooseOwn(BuildContext context) => showSheet(
    context,
    title: 'Your filters',
    text: 'Choose the ones to show at the top of Inbox.',
    content: (sheet) {
      final store = MoneyScope.of(sheet);
      final settings = store.now.settings;
      final own = settings.inboxFilters;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          ChoiceButtons([
            for (final filter in InboxFilter.values)
              SheetChoice(
                name: filter.name,
                icon: own.contains(filter) ? AppIcon.check : AppIcon.plus,
                isChosen: own.contains(filter),
                onTap: () {
                  final isOn = own.contains(filter);
                  final next = {
                    for (final one in InboxFilter.values)
                      if (one == filter ? !isOn : own.contains(one)) one,
                  };
                  store.change(store.now.copyWith(settings: settings.copyWith(inboxFilters: next)));
                  if (isOn && chosen.filter == filter) onChoose(ChosenFilter.all);
                },
              ),
          ]),
          BigButton('Done', onTap: () => Navigator.pop(sheet)),
        ],
      );
    },
  );
}

class _Chip extends StatelessWidget {
  const _Chip(this.name, {required this.isOn, this.count = 0, this.hasMore = false, required this.onTap});

  final String name;
  final bool isOn;
  final int count;

  /// A tap opens a list to pick from.
  final bool hasMore;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final fill = isOn ? look.main : Fill(look.tint, look.ink);
    return TapArea(
      onTap: onTap,
      label: count == 0 ? name : '$name, $count',
      isChosen: isOn,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Container(
            constraints: const BoxConstraints(minHeight: 34),
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
            decoration: look.box(fill.color, corner: 17, outlineWidth: 1.5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                Words(name, heavy: true, color: fill.text),
                if (count > 0) Words('$count', size: WordSize.small, heavy: true, color: fill.text),
                if (hasMore) LineIcon(AppIcon.down, size: 14, color: fill.text, thickness: 2.2),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
