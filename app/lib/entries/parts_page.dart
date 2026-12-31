import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../money/changes.dart';
import '../money/days.dart';
import '../money/entry.dart';
import '../money/money_store.dart';
import '../money/split.dart';
import '../money/taka.dart';
import '../shared/ask_amount.dart';
import '../shared/choice_sheet.dart';
import '../shared/detail_page.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';
import '../shared/tick_box.dart';
import 'ask.dart';

/// The parts of one split entry (T13). The entry's own category comes first and holds the rest, so the parts always
/// add up. Each change saves at once, with Undo in the notice.
class PartsPage extends StatelessWidget {
  const PartsPage(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context) {
    final money = MoneyScope.of(context).now;
    final entry = money.entries.where((e) => e.id == id).firstOrNull;
    if (entry == null) return const DetailPage(title: 'This entry was removed');
    final tooMuch = entry.partsTooMuch;
    return DetailPage(
      title: 'Split ${showTaka(entry.amount)}',
      subtitle: '${entry.shownName}, ${entry.day.longName}',
      children: [
        ListCard(
          children: [
            CardHeading('Parts', badges: [Badge(showTaka(entry.amount), Look.of(context).spending[1])]),
            ListRow(
              icon: money.iconOf(entry.category),
              name: entry.category,
              detail: tooMuch ? 'Parts are ${showTaka(-entry.rest)} too much' : 'The rest',
              needsAnswer: tooMuch,
              amount: showTaka(tooMuch ? entry.amount : entry.rest),
              hasLine: false,
              hasArrow: true,
              onTap: () => _askRestCategory(context, entry),
            ),
            for (final part in entry.parts)
              ListRow(
                icon: money.iconOf(part.category),
                name: part.category,
                detail: tooMuch ? 'Not counted until answered' : _goesWith(money.entries, part),
                amount: showTaka(part.amount),
                hasArrow: true,
                onTap: () => _showPart(context, entry, part),
              ),
            ListRow(icon: AppIcon.plus, name: 'Add a part', hasArrow: true, onTap: () => addPart(context, entry.id)),
          ],
        ),
        ListCard(
          children: [
            ListRow(
              icon: AppIcon.back,
              name: 'Make it one again',
              detail: 'All of it goes back to ${entry.category}',
              hasLine: false,
              hasArrow: true,
              isDestructive: true,
              onTap: () {
                _save(context, entry, entry.copyWith(parts: const []), 'Split removed');
                Navigator.pop(context);
              },
            ),
          ],
        ),
      ],
    );
  }

  static String _goesWith(List<Entry> entries, Part part) {
    final other = entries.where((e) => e.id == part.goesWith).firstOrNull;
    return other == null ? '' : 'Goes with ${other.shownName}, ${other.day.shortName}';
  }

  void _askRestCategory(BuildContext context, Entry entry) => askCategory(
    context,
    text: 'Sumbeam remembers this for ${entry.shownName}.',
    chosen: entry.category,
    except: {for (final p in entry.parts) p.category},
    onChoose: (category) {
      final store = MoneyScope.read(context);
      final now = store.now.entries.firstWhere((e) => e.id == entry.id);
      store.change(
        store.now.withChanged(now, now.copyWith(category: category)).remembering(entry.name, category),
        notice: 'New ${entry.shownName} entries will be $category',
      );
    },
  );

  void _showPart(BuildContext context, Entry entry, Part part) {
    final money = MoneyScope.read(context).now;
    final other = money.entries.where((e) => e.id == part.goesWith).firstOrNull;
    showSheet(
      context,
      title: '${part.category}, ${showTaka(part.amount)}',
      content: (sheet) {
        void then(VoidCallback action) {
          Navigator.pop(sheet);
          action();
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListRow(
              icon: AppIcon.wallet,
              name: 'Amount',
              hasLine: false,
              hasArrow: true,
              onTap: () => then(() => _askAmount(context, entry, part)),
            ),
            ListRow(
              icon: money.iconOf(part.category),
              name: 'Category',
              hasArrow: true,
              onTap: () => then(
                () => askCategory(
                  context,
                  chosen: part.category,
                  except: {entry.category, for (final p in entry.parts) p.category}..remove(part.category),
                  onChoose: (category) =>
                      _replace(context, entry, part, part.copyWith(category: category), 'Now $category'),
                ),
              ),
            ),
            ListRow(
              icon: AppIcon.link,
              name: 'Goes with',
              detail: other == null ? 'Link an entry' : '${other.shownName}, ${other.day.shortName}',
              hasArrow: true,
              onTap: () => then(() => _askLink(context, entry, part)),
            ),
            ListRow(
              icon: AppIcon.trash,
              name: 'Remove this part',
              detail: 'Its ${showTaka(part.amount)} goes back to ${entry.category}',
              isDestructive: true,
              onTap: () => then(() {
                final left = [...entry.parts.where((p) => p.category != part.category)];
                _save(context, entry, entry.copyWith(parts: left), left.isEmpty ? 'Split removed' : 'Part removed');
                // The split ends with its last other part, so the entry's own page shows again.
                if (left.isEmpty) Navigator.pop(context);
              }),
            ),
          ],
        );
      },
    );
  }

  void _askAmount(BuildContext context, Entry entry, Part part) {
    final most = MoneyScope.read(context).now.mostFor(entry, part: part);
    openFullPage(
      context,
      AskAmount(
        title: 'How much is for ${part.category}?',
        start: part.amount,
        most: most,
        help: (typed) => (typed ?? 0) > most
            ? 'Leave some for ${entry.category}.'
            : '${entry.category} keeps ${showTaka(most + 1 - (typed ?? 0))}.',
        onSave: (amount) => _replace(context, entry, part, part.copyWith(amount: amount), 'Amount changed'),
      ),
    );
  }

  void _askLink(BuildContext context, Entry entry, Part part) {
    final choices = MoneyScope.read(context).now.linkChoices(entry);
    void link(String? to, String notice) => _replace(context, entry, part, part.copyWith(goesWith: to), notice);
    showSheet(
      context,
      title: 'Which entry does it go with?',
      text: choices.isEmpty ? 'No spending within 30 days.' : 'Totals don’t change.',
      content: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, other) in choices.indexed)
            ListRow(
              picture: TickBox(other.id == part.goesWith),
              name: '${other.shownName}, ${showTaka(other.amount)}, ${other.day.shortName}',
              hasLine: i > 0,
              onTap: () {
                Navigator.pop(sheet);
                link(other.id, 'Goes with ${other.shownName}');
              },
            ),
          if (part.goesWith != null)
            ListRow(
              icon: AppIcon.close,
              name: 'Unlink',
              isDestructive: true,
              onTap: () {
                Navigator.pop(sheet);
                link(null, 'Unlinked');
              },
            ),
        ],
      ),
    );
  }

  static void _replace(BuildContext context, Entry entry, Part old, Part part, String notice) {
    final now = MoneyScope.read(context).now.entries.firstWhere((e) => e.id == entry.id);
    _save(
      context,
      now,
      now.copyWith(parts: [for (final p in now.parts) p.category == old.category ? part : p]),
      notice,
    );
  }

  static void _save(BuildContext context, Entry old, Entry changed, String notice) {
    final store = MoneyScope.read(context);
    store.change(store.now.withChanged(old, changed), notice: notice);
  }
}

/// Asks for a new part's amount, then its category, and adds it. The first part opens the split page.
void addPart(BuildContext context, String id) {
  final store = MoneyScope.read(context);
  final entry = store.now.entries.firstWhere((e) => e.id == id);
  final most = store.now.mostFor(entry);
  openFullPage(
    context,
    AskAmount(
      title: 'How much is for something else?',
      saveName: 'Next',
      most: most,
      help: (typed) => (typed ?? 0) > most
          ? 'Leave some for ${entry.category}.'
          : '${entry.category} keeps ${showTaka(entry.rest - (typed ?? 0))}.',
      onSave: (amount) => askCategory(
        context,
        except: {entry.category, for (final p in entry.parts) p.category},
        onChoose: (category) {
          final now = store.now.entries.firstWhere((e) => e.id == id);
          store.change(
            store.now.withChanged(now, now.copyWith(parts: [...now.parts, Part(category, amount)])),
            notice: '${showTaka(amount)} is now $category',
          );
          if (!now.isSplit && context.mounted) openPage(context, PartsPage(id));
        },
      ),
    ),
  );
}
