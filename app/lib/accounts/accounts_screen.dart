import 'dart:math';

import 'package:flutter/widgets.dart';

import '../halal/give_away_page.dart';
import '../halal/halal_parts.dart';
import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/account.dart';
import '../money/days.dart';
import '../money/fee_year.dart';
import '../money/halal.dart';
import '../money/money_store.dart';
import '../money/my_money.dart';
import '../money/taka.dart';
import '../shared/account_icon.dart';
import '../shared/open_page.dart';
import '../shared/scroll_page.dart';
import '../shared/share_bar.dart';
import '../shared/slide_to_remove.dart';
import '../shared/small_parts.dart';
import '../shared/split_page.dart';
import 'account_page.dart';
import 'add_account.dart';
import 'add_investment.dart';
import 'closed_cards_page.dart';
import 'investments_card.dart';
import 'remove_account.dart';

/// Where the money is, what is owed on cards, and what is invested.
class AccountsScreen extends StatelessWidget {
  const AccountsScreen({super.key});

  /// The first row, which is open beside the list at first.
  static Widget? firstOf(MyMoney money) {
    final first =
        _largestFirst(money.accounts.where((a) => !a.isCard)).firstOrNull ??
        _largestFirst(money.accounts.where((a) => a.isCard)).firstOrNull;
    return first == null ? null : AccountPage(first.name);
  }

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final money = MoneyScope.of(context).now;
    final own = _largestFirst(money.accounts.where((a) => !a.isCard));
    final cards = _largestFirst(money.accounts.where((a) => a.isCard && !a.isDone));
    final closed = [...money.accounts.where((a) => a.isCard && a.isDone)];
    final running = [...money.investments.where((i) => !i.isFinished)];
    final buttons = PageButtons(data: money);
    return ScrollPage(
      title: showTaka(money.have),
      buttons: buttons,
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Semantics(header: true, child: Words('You have', color: look.quietInk)),
                  ),
                  buttons,
                ],
              ),
              ShrinkToFit(child: Words(showTaka(money.have), size: WordSize.huge, heavy: true)),
              const SizedBox(height: 4),
              Paragraph(_subtitle(own), color: look.quietInk),
              if (money.leftToGive > 0) ...[const SizedBox(height: 12), const GiveAwayCard()],
              if (own.isNotEmpty) ...[const SizedBox(height: 12), _AccountsCard(accounts: own, shades: look.income)],
              if (cards.isNotEmpty) ...[
                const SizedBox(height: 12),
                _AccountsCard(
                  accounts: cards,
                  shades: look.spending,
                  heading: CardHeading(
                    'You owe',
                    // Extra on a card never lowers what is owed on the others.
                    badges: [Badge(showTaka(cards.fold(0, (sum, c) => sum + max(0, c.amount ?? 0))), look.spending[1])],
                  ),
                ),
              ],
              if (running.isNotEmpty) ...[const SizedBox(height: 12), InvestmentsCard(investments: running)],
              if (money.keptApart.isNotEmpty && money.leftToGive == 0) ...[
                const SizedBox(height: 12),
                ListCard(
                  children: [
                    ListRow(
                      icon: AppIcon.gift,
                      name: 'Interest',
                      detail: 'All given away',
                      hasLine: false,
                      hasArrow: true,
                      onTap: () => openPage(context, const GiveAwayPage()),
                    ),
                  ],
                ),
              ],
              if (closed.isNotEmpty) ...[
                const SizedBox(height: 12),
                ListCard(
                  children: [
                    ListRow(
                      icon: AppIcon.card,
                      name: 'Closed cards',
                      hasLine: false,
                      hasArrow: true,
                      onTap: () => openPage(context, const ClosedCardsPage()),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              ListCard(
                children: [
                  ListRow(
                    icon: AppIcon.plus,
                    name: 'Add an account',
                    detail: 'Bank, card, MFS or cash',
                    hasLine: false,
                    hasArrow: true,
                    onTap: () => openFullPage(context, const AddAccount()),
                  ),
                  ListRow(
                    icon: AppIcon.plus,
                    name: 'Add an investment',
                    detail: 'Fund, DPS, farm project or shares',
                    hasArrow: true,
                    onTap: () => openFullPage(context, const AddInvestment()),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  static List<Account> _largestFirst(Iterable<Account> accounts) =>
      accounts.toList()..sort((a, b) => (b.amount ?? 0).compareTo(a.amount ?? 0));

  String _subtitle(List<Account> own) {
    final missing = [
      for (final account in own)
        if (account.amount == null) account.name,
    ];
    if (missing.isNotEmpty) return 'Without ${missing.join(' and ')}';
    if (own.isEmpty) return 'In no accounts yet';
    return 'In ${own.length} ${own.length == 1 ? 'account' : 'accounts'}';
  }
}

/// Accounts of one sort, with a bar that shows how large each one is.
class _AccountsCard extends StatelessWidget {
  const _AccountsCard({required this.accounts, required this.shades, this.heading});

  final List<Account> accounts;
  final List<Fill> shades;
  final Widget? heading;

  @override
  Widget build(BuildContext context) {
    final money = MoneyScope.of(context).now;
    String? note(Account account) =>
        money.noteFor(account) ??
        (account.lockedBillOn == null ? null : account.detail(money.today)) ??
        (money.includesInterest(account.name) ? 'Includes interest' : null) ??
        money.feeYearOf(account)?.note;
    // A card's own word comes first: a closed one says when, and one with extra says so.
    String? cardWord(Account account) => !account.isCard
        ? null
        : (account.amount ?? 0) < 0
        ? 'Extra'
        : account.closedOn == null
        ? null
        : 'Closed ${account.closedOn!.longName}';
    final amounts = [
      for (final account in accounts)
        if ((account.amount ?? 0) > 0) account.amount!,
    ];
    return ListCard(
      children: [
        ?heading,
        if (amounts.length > 1) ShareBar(amounts: amounts, shades: shades),
        for (final (i, account) in accounts.indexed)
          SlideToRemove(
            key: ValueKey(account.name),
            label: 'Remove ${account.name}',
            onRemove: () => askToRemove(context, account),
            child: ListRow(
              picture: AccountIcon(account, shade: (account.amount ?? 0) > 0 ? ShareBar.shadeAt(i, shades) : null),
              name: account.name,
              detail: cardWord(account) ?? note(account) ?? account.line(money.today),
              needsAnswer: account.amount == null || (cardWord(account) == null && note(account) != null),
              amount: account.amount == null
                  ? 'Add'
                  : showTaka(account.isCard ? account.amount!.abs() : account.amount!),
              hasLine: i > 0,
              hasArrow: true,
              isOpen: Beside.isOpen(context, AccountPage(account.name)),
              onTap: () => openPage(context, AccountPage(account.name)),
            ),
          ),
      ],
    );
  }
}
