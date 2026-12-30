import 'package:flutter/widgets.dart';

import '../activity/activity_days.dart';
import '../card_fee/annual_fee_card.dart';
import '../halal/halal_parts.dart';
import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/account.dart';
import '../money/days.dart';
import '../money/entry.dart';
import '../money/halal.dart';
import '../money/money_store.dart';
import '../money/my_money.dart';
import '../money/taka.dart';
import '../shared/account_icon.dart';
import '../shared/big_button.dart';
import '../shared/bottom_bar.dart';
import '../shared/detail_page.dart';
import '../shared/entry_row.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';
import '../shared/tap_area.dart';
import '../shared/split_page.dart';
import 'close_card.dart';
import 'correct_amount.dart';
import 'edit_account.dart';
import 'card_face.dart';
import 'card_picture_page.dart';
import 'limit_card.dart';
import 'bill_password.dart';
import 'locked_bill.dart';
import 'statements_card.dart';
import 'pay_card.dart';
import 'remove_account.dart';

/// One account: its amount, a card's bill, and its latest entries.
class AccountPage extends StatefulWidget implements AboutOne {
  const AccountPage(this.name, {super.key});

  /// What it is called when the page opens. The person can change that here.
  final String name;

  @override
  Object get one => name;

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  String? _mark;

  static bool _isIn(Account whole, String? mark) => whole.merged.any((part) => part.mark == mark || part.name == mark);

  @override
  Widget build(BuildContext context) {
    final money = MoneyScope.of(context).now;
    final mark = _mark ??= money.accountCalled(widget.name)?.mark;
    final account =
        money.accounts.where((a) => a.mark == mark || a.name == mark).firstOrNull ??
        // It was just merged, so this page goes on with the account it is part of.
        money.accounts.where((a) => _isIn(a, mark)).firstOrNull;
    if (account == null) return const DetailPage(title: 'This account isn’t in your list any more');
    final name = account.name;
    final amount = account.amount;
    final icon = account.logo == null ? null : AccountIcon(account, size: 56);
    return DetailPage(
      picture: account.isCard
          ? TapArea(
              onTap: () => openPage(context, CardPicturePage(name)),
              label: 'Card picture',
              child: CardFace(account),
            )
          : icon,
      title: !account.isCard || amount == null
          ? name
          : amount < 0
          ? 'Extra on $name'
          : 'You owe on $name',
      amount: amount == null ? null : _amount(account, amount),
      subtitle: _subtitle(account, money.today),
      children: [
        _buttons(context, account),
        if (money.noteFor(account) case final note?)
          ListCard(
            children: [
              ListRow(
                icon: AppIcon.help,
                name: note,
                detail: 'Answer it in Inbox',
                needsAnswer: true,
                hasLine: false,
                hasArrow: true,
                onTap: () => openInbox(context),
              ),
            ],
          ),
        if (account.lockedBillOn != null) LockedBillCard(account),
        if (account.bill case final bill?) _BillCard(account: account, bill: bill),
        if (account.isCard && !account.isClosed) LimitCard(account),
        if (account.isCard) StatementsCard(account),
        if (money.isHalal && account.isCard) CardInterest(account),
        if (account.isCard && !account.isClosed) AnnualFeeCard(account),
        _LatestCard(name: name, money: money),
        ListCard(
          children: [
            const CardHeading('This account'),
            if (money.isHalal && (account.isCard || account.kind == AccountKind.bank)) IslamicSwitch(account),
            if (account.lockedBillOn != null || money.statements.any((s) => s.card == name))
              ListRow(
                icon: AppIcon.lock,
                name: 'Bill password',
                detail: 'Kept on this phone only',
                hasArrow: true,
                onTap: () => askBillPassword(context, account, isSaved: true),
              ),
            ListRow(
              icon: AppIcon.note,
              name: 'Edit this account',
              detail: account.whichOne,
              hasArrow: true,
              onTap: () => openFullPage(context, EditAccount(account)),
            ),
            if (account.isCard)
              account.isClosed
                  ? ListRow(icon: AppIcon.card, name: 'Open this card', onTap: () => openAgain(context, account))
                  : ListRow(
                      icon: AppIcon.card,
                      name: 'Close this card',
                      hasArrow: true,
                      isDestructive: true,
                      onTap: () => askToClose(context, account),
                    ),
            ListRow(
              icon: AppIcon.trash,
              name: 'Remove this account',
              detail: 'You choose what happens to its entries',
              hasArrow: true,
              isDestructive: true,
              onTap: () => askToRemove(context, account),
            ),
          ],
        ),
      ],
    );
  }

  /// A card's extra shows without a minus. A dollar part that owes is counted at the last known rate (CC19).
  String _amount(Account account, int amount) {
    if (!account.isCard) return showTaka(amount);
    return '${account.limit.isRough && amount > 0 ? '~' : ''}${showTaka(amount.abs())}';
  }

  /// A card's bill card says what is due, so the subtitle shows only without one.
  String? _subtitle(Account account, DateTime today) {
    if (account.closedOn case final day?) return 'Closed ${day.longName}';
    if (account.amount == null) return 'No amount yet, so it’s left out of your total.';
    if (!account.isCard) return account.detail(today);
    if (account.amount! < 0 || account.bill != null || account.lockedBillOn != null) return null;
    if (account.amount! == 0) return 'Nothing to pay right now';
    return account.hasSkippedBill ? 'You skipped this month’s bill.' : 'This month’s bill isn’t here yet.';
  }

  Widget _buttons(BuildContext context, Account account) {
    void correct() => askForAmount(context, account);
    if (account.amount == null) return BigButton('Add the amount', onTap: correct);
    if (account.isCard && account.amount! > 0) {
      return ButtonPair(
        BigButton('I paid this', onTap: () => askWhatPaid(context, account)),
        BigButton('Correct it', isMain: false, onTap: correct),
      );
    }
    return BigButton(account.kind == AccountKind.cash ? 'Count it again' : 'Correct the balance', onTap: correct);
  }
}

class _BillCard extends StatelessWidget {
  const _BillCard({required this.account, required this.bill});

  final Account account;
  final CardBill bill;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final toPay = account.toPay;
    final notYet = account.amount! - toPay;
    return ListCard(
      children: [
        CardHeading('This month’s bill', badges: [if (toPay > 0) Badge(showTaka(toPay), look.spending[1])]),
        if (toPay > 0)
          ListRow(
            icon: AppIcon.bill,
            name: 'Pay by ${bill.dueOn.longName}',
            detail:
                '${bill.progress}${bill.minimum == null ? 'The full amount due' : 'The least you can pay is ${showTaka(bill.minimum!)}'}',
          )
        else
          ListRow(icon: AppIcon.check, name: 'Paid in full', detail: 'The bill was ${showTaka(bill.amount)}'),
        if (notYet > 0)
          ListRow(
            icon: AppIcon.shopping,
            name: 'Not on this bill yet',
            detail: 'It comes on the next one',
            amount: showTaka(notYet),
          ),
        switch (bill.from) {
          BillFrom.email => ListRow(
            icon: AppIcon.mail,
            name: 'Read from the bank’s email',
            detail: bill.arrivedOn.longName,
          ),
          BillFrom.lockedFile => ListRow(
            icon: AppIcon.mail,
            name: 'Read from a locked bill',
            detail: '${bill.arrivedOn.longName}, opened with your card’s last four digits',
          ),
          BillFrom.person => ListRow(
            icon: AppIcon.note,
            name: 'You typed it',
            detail: bill.arrivedOn.longName,
            hasArrow: true,
            onTap: () => askForBill(context, account),
          ),
        },
        if (toPay > 0)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Paragraph(
              'The bill isn’t counted as spending, because your purchases already are.',
              color: look.quietInk,
            ),
          ),
      ],
    );
  }
}

class _LatestCard extends StatelessWidget {
  const _LatestCard({required this.name, required this.money});

  final String name;
  final MyMoney money;

  @override
  Widget build(BuildContext context) {
    final entries = latestFirst(money.entries.where((e) => e.account == name || e.toAccount == name));
    return ListCard(
      children: [
        const CardHeading('Latest'),
        for (final entry in entries.take(6)) EntryRow(entry, today: money.today),
        if (entries.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Paragraph('No entries yet.', color: Look.of(context).quietInk),
          ),
        if (entries.length > 6)
          ListRow(
            icon: AppIcon.list,
            name: 'See all ${entries.length}',
            detail: 'In Activity',
            hasArrow: true,
            onTap: () => TabScope.of(context).goTo(AppTab.activity, activity: ActivityChoice(search: name)),
          ),
      ],
    );
  }
}
