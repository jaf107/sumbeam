import 'package:flutter/widgets.dart';

import '../activity/activity_days.dart';
import '../look/icons.dart';
import '../money/days.dart';
import '../money/entry.dart';
import '../money/money_store.dart';
import '../money/split.dart';
import '../shared/detail_page.dart';
import '../shared/search_field.dart';
import '../shared/small_parts.dart';
import '../shared/tick_box.dart';

/// Picks the entry that a part of a split goes with (T13). The nearest spending shows first, and the search finds any
/// other, however old. The list stands last, so searching moves nothing above it.
class LinkPage extends StatefulWidget {
  const LinkPage(this.entry, {super.key, required this.linked, required this.onLink});

  final Entry entry;

  /// The id of the entry it goes with now, or null.
  final String? linked;

  /// Called with null to unlink.
  final ValueChanged<Entry?> onLink;

  @override
  State<LinkPage> createState() => _LinkPageState();
}

class _LinkPageState extends State<LinkPage> {
  /// More than this is a long list to read, and the search is quicker.
  static const _most = 20;

  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _pick(Entry? other) {
    Navigator.pop(context);
    widget.onLink(other);
  }

  @override
  Widget build(BuildContext context) {
    final money = MoneyScope.of(context).now;
    final linked = money.entries.where((e) => e.id == widget.linked).firstOrNull;
    final choice = ActivityChoice(search: _search.text);
    final found = [...money.linkChoices(widget.entry).where(choice.matches)];
    final heading = switch (found.length) {
      0 => choice.isSearching ? 'Nothing found' : 'No other spending yet',
      > _most => 'The nearest $_most of ${found.length}',
      _ => 'Nearest first',
    };
    return DetailPage(
      title: 'Which entry does it go with?',
      titleMayWrap: true,
      subtitle: 'Totals don’t change.',
      children: [
        SearchField(
          controller: _search,
          label: 'Search your spending',
          hint: 'Shop, amount or day',
          onChanged: () => setState(() {}),
        ),
        if (widget.linked != null)
          ListCard(
            children: [
              ListRow(
                icon: AppIcon.close,
                name: 'Unlink',
                detail: linked == null ? '' : '${linked.shownName}, ${linked.day.shortName}',
                hasLine: false,
                isDestructive: true,
                onTap: () => _pick(null),
              ),
            ],
          ),
        ListCard(
          children: [
            CardHeading(heading),
            for (final other in found.take(_most))
              ListRow(
                picture: TickBox(other.id == widget.linked),
                name: other.shownName,
                // The year too, because an older entry can be from another one.
                detail: '${other.day.shortName} ${other.day.year}, ${other.categories}',
                amount: other.amountText,
                onTap: () => _pick(other),
              ),
          ],
        ),
      ],
    );
  }
}
