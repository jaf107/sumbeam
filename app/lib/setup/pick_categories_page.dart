import 'package:flutter/widgets.dart';

import '../entries/ask.dart';
import '../loading/shop_answers.dart';
import '../look/icons.dart';
import '../look/look.dart';
import '../money/changes.dart';
import '../money/money_store.dart';
import '../money/taka.dart';
import '../shared/account_badge.dart';
import '../shared/big_button.dart';
import '../shared/detail_page.dart';
import '../shared/small_button.dart';
import '../shared/small_parts.dart';
import '../shared/tick_box.dart';
import '../shared/split_page.dart';

/// Every shop without a category, the biggest first, each with a guess to check. Nothing is saved before the button.
class PickCategoriesPage extends StatefulWidget {
  const PickCategoriesPage({super.key});

  @override
  State<PickCategoriesPage> createState() => _PickCategoriesPageState();
}

class _PickCategoriesPageState extends State<PickCategoriesPage> {
  /// What the person chose, by the shop's name.
  final _chosen = <String, String>{};

  /// The names of the ticked shops while several are picked, and null otherwise.
  Set<String>? _picked;

  String? _categoryOf(UnsortedShop shop) => _chosen[shop.name] ?? guessCategory(shop.name);

  void _save(Map<UnsortedShop, String> ready, {required bool isAll}) {
    final store = MoneyScope.read(context);
    store.change(
      store.now.withShopsSorted(ready),
      notice: ready.length == 1 ? '1 shop has a category' : '${ready.length} shops have a category',
    );
    if (isAll && !TopPage.of(context)) Navigator.pop(context);
  }

  /// The category is only chosen here. Saving is still the button's job, as for one shop.
  void _giveAll(Set<String> names) => askCategory(
    context,
    title: names.length == 1 ? 'Category' : 'Category for ${names.length} shops',
    onChoose: (category) => setState(() {
      for (final name in names) {
        _chosen[name] = category;
      }
      _picked = null;
    }),
  );

  @override
  Widget build(BuildContext context) {
    final money = MoneyScope.of(context).now;
    final look = Look.of(context);
    final shops = money.unsortedShops;
    final ready = {for (final shop in shops) shop: ?_categoryOf(shop)};
    if (shops.isEmpty) {
      return const DetailPage(title: 'Pick categories', subtitle: 'Every shop has a category.');
    }
    final picked = _picked;
    return DetailPage(
      title: 'Pick categories',
      subtitle: 'Pick once, and every payment there gets it.',
      corner: SmallButton(
        picked == null ? 'Select' : 'Done',
        icon: picked == null ? AppIcon.check : AppIcon.close,
        onTap: () => setState(() => _picked = picked == null ? {} : null),
      ),
      children: [
        ListCard(
          children: [
            for (final (i, shop) in shops.indexed)
              ListRow(
                picture: picked != null
                    ? TickBox(picked.contains(shop.name))
                    : RoundIcon(
                        _categoryOf(shop) == null ? AppIcon.help : money.iconOf(_categoryOf(shop)!),
                        _categoryOf(shop) == null ? Fill(look.alert, look.alertText) : Fill(look.tint, look.ink),
                      ),
                name: shop.shownName,
                detail:
                    '${_categoryOf(shop) ?? 'Choose'}, ${shop.entries.length == 1 ? 'once' : '${shop.entries.length} times'}',
                amount: showTaka(shop.amount),
                hasLine: i > 0,
                onTap: picked != null
                    ? () =>
                          setState(() => picked.contains(shop.name) ? picked.remove(shop.name) : picked.add(shop.name))
                    : () => askCategory(
                        context,
                        title: shop.shownName,
                        chosen: _categoryOf(shop),
                        onChoose: (category) => setState(() => _chosen[shop.name] = category),
                      ),
              ),
          ],
        ),
        // In the same place as the save button, so nothing moves.
        if (picked != null)
          BigButton(
            picked.length == 1 ? 'Give it a category' : 'Give them one category',
            onTap: picked.isEmpty ? null : () => _giveAll(picked),
          )
        else
          BigButton(
            ready.length == 1 ? 'Save 1 shop' : 'Save ${ready.length} shops',
            onTap: ready.isEmpty ? null : () => _save(ready, isAll: ready.length == shops.length),
          ),
      ],
    );
  }
}
