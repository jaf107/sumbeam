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
import '../shared/small_parts.dart';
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

  String? _categoryOf(UnsortedShop shop) => _chosen[shop.name] ?? guessCategory(shop.name);

  void _save(Map<UnsortedShop, String> ready, {required bool isAll}) {
    final store = MoneyScope.read(context);
    store.change(
      store.now.withShopsSorted(ready),
      notice: ready.length == 1 ? '1 shop has a category' : '${ready.length} shops have a category',
    );
    if (isAll && !TopPage.of(context)) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final money = MoneyScope.of(context).now;
    final look = Look.of(context);
    final shops = money.unsortedShops;
    final ready = {for (final shop in shops) shop: ?_categoryOf(shop)};
    if (shops.isEmpty) {
      return const DetailPage(title: 'Pick categories', subtitle: 'Every shop has a category.');
    }
    return DetailPage(
      title: 'Pick categories',
      subtitle: 'Pick once, and every payment there gets it.',
      children: [
        ListCard(
          children: [
            for (final (i, shop) in shops.indexed)
              ListRow(
                picture: RoundIcon(
                  _categoryOf(shop) == null ? AppIcon.help : money.iconOf(_categoryOf(shop)!),
                  _categoryOf(shop) == null ? Fill(look.alert, look.alertText) : Fill(look.tint, look.ink),
                ),
                name: shop.shownName,
                detail:
                    '${_categoryOf(shop) ?? 'Choose'}, ${shop.entries.length == 1 ? 'once' : '${shop.entries.length} times'}',
                amount: showTaka(shop.amount),
                hasLine: i > 0,
                onTap: () => askCategory(
                  context,
                  title: shop.shownName,
                  chosen: _categoryOf(shop),
                  onChoose: (category) => setState(() => _chosen[shop.name] = category),
                ),
              ),
          ],
        ),
        BigButton(
          ready.length == 1 ? 'Save 1 shop' : 'Save ${ready.length} shops',
          onTap: ready.isEmpty ? null : () => _save(ready, isAll: ready.length == shops.length),
        ),
      ],
    );
  }
}
