import 'package:flutter/widgets.dart';

import '../halal/give_away_page.dart';
import '../halal/halal_parts.dart';
import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/changes.dart';
import '../money/days.dart';
import '../money/entry.dart';
import '../money/halal.dart';
import '../money/money_store.dart';
import '../money/taka.dart';
import '../shared/account_icon.dart';
import '../shared/ask_amount.dart';
import '../shared/ask_words.dart';
import '../shared/big_button.dart';
import '../shared/day_sheet.dart';
import '../shared/detail_page.dart';
import '../shared/open_page.dart';
import '../shared/small_parts.dart';
import '../shared/split_page.dart';
import '../why/why_page.dart';
import 'ask.dart';

/// One entry: every part can be changed, and it says where it came from.
class EntryPage extends StatelessWidget implements AboutOne {
  const EntryPage(this.id, {super.key});

  final String id;

  @override
  Object get one => id;

  @override
  Widget build(BuildContext context) {
    final money = MoneyScope.of(context).now;
    final entry = money.entries.where((e) => e.id == id).firstOrNull;
    if (entry == null) return const DetailPage(title: 'This entry was removed');

    final day = entry.day == money.today ? 'Today' : entry.day.longName;
    final where = entry.toAccount == null ? entry.account : '${entry.account} to ${entry.toAccount}';
    final back = entry.paidBack == 0
        ? ''
        : '. ${showTaka(entry.paidBack)} of ${showTaka(entry.wholeAmount)} was paid back.';
    return DetailPage(
      title: entry.shownName,
      amount: '${entry.kind == EntryKind.income ? '+' : ''}${entry.amountText}',
      subtitle: '$day, $where$back${_inOtherMoney(entry)}',
      children: [
        ListCard(children: _parts(context, entry, money.today)),
        ..._aboutInterest(context, entry),
        _SourceCard(entry),
        ListCard(
          children: [
            const CardHeading('Not right?'),
            if (entry.kind != EntryKind.income) _otherKind(context, entry),
            if (entry.kind == EntryKind.spent && money.leftToGive > 0 && !money.isInterestPaid(entry))
              ListRow(
                icon: AppIcon.gift,
                name: 'This was interest I gave away',
                detail: 'Takes it off what’s left to give',
                hasArrow: true,
                onTap: () => _save(context, entry, entry.asGivenAway(), 'Marked as interest given away'),
              ),
            ListRow(
              icon: AppIcon.trash,
              name: 'Delete this entry',
              detail: 'You can undo it',
              hasArrow: true,
              onTap: () {
                final store = MoneyScope.read(context);
                store.change(store.now.withoutEntry(entry), notice: '${entry.shownName} deleted');
                Navigator.pop(context);
              },
            ),
          ],
        ),
      ],
    );
  }

  /// What it was in dollars, and that the taka amount may still change a little.
  static String _inOtherMoney(Entry entry) => switch (entry.foreign) {
    null => '',
    final foreign when entry.isRough => '. ${foreign.text}, so about this much until the card bill is paid.',
    final foreign => '. ${foreign.text}.',
  };

  List<Widget> _parts(BuildContext context, Entry entry, DateTime today) {
    void save(Entry changed, String notice) => _save(context, entry, changed, notice);
    final isMoved = entry.kind == EntryKind.moved;
    return [
      if (entry.kind == EntryKind.spent)
        ListRow(
          icon: MoneyScope.of(context).now.iconOf(entry.category),
          name: 'Category',
          detail: entry.category,
          hasLine: false,
          hasArrow: true,
          onTap: () => askCategory(
            context,
            text: 'Sumbeam remembers this for ${entry.shownName}.',
            chosen: entry.category,
            onChoose: (category) {
              final store = MoneyScope.read(context);
              store.change(
                store.now.withChanged(entry, entry.copyWith(category: category)).remembering(entry.name, category),
                notice: 'New ${entry.shownName} entries will be $category',
              );
            },
          ),
        ),
      if (entry.kind == EntryKind.income)
        ListRow(
          icon: MoneyScope.of(context).now.iconOfKind(entry.name),
          name: 'Kind',
          detail: MoneyScope.of(context).now.incomeKinds.contains(entry.name) ? entry.name : 'Choose',
          hasLine: false,
          hasArrow: true,
          onTap: () => askIncomeKind(
            context,
            chosen: entry.name,
            onChoose: (kind) => save(entry.copyWith(name: kind), 'Now called $kind'),
          ),
        ),
      ListRow(
        icon: AppIcon.wallet,
        name: 'Amount',
        detail: showTaka(entry.wholeAmount),
        hasLine: !isMoved,
        hasArrow: true,
        onTap: () => openFullPage(
          context,
          AskAmount(
            title: '${entry.shownName}, the right amount',
            start: entry.wholeAmount,
            help: (_) => '${entry.wasTyped ? 'You typed' : 'The message said'} ${showTaka(entry.wholeAmount)}.',
            onSave: (amount) => save(
              // Friends can't have paid back more than it cost.
              entry.copyWith(amount: amount, paidBack: entry.paidBack > amount ? 0 : null),
              'Amount changed',
            ),
          ),
        ),
      ),
      ListRow(
        icon: AppIcon.calendar,
        name: 'Date',
        detail: entry.day == today ? 'Today' : entry.day.longName,
        hasArrow: true,
        onTap: () => showDays(
          context,
          today: today,
          chosen: entry.day,
          onChoose: (day) => save(entry.copyWith(day: day), 'Date changed'),
        ),
      ),
      ListRow(
        icon: AppIcon.wallet,
        picture: _logo(context, entry.account),
        name: isMoved ? 'From' : 'Account',
        detail: entry.account,
        hasArrow: true,
        onTap: () => askAccount(
          context,
          chosen: entry.account,
          except: entry.toAccount,
          onChoose: (name) => save(entry.copyWith(account: name), 'Account changed'),
        ),
      ),
      if (isMoved && entry.interest != Interest.givenAway)
        ListRow(
          icon: AppIcon.wallet,
          picture: _logo(context, entry.toAccount),
          name: 'To',
          detail: entry.toAccount ?? '',
          hasArrow: true,
          onTap: () => askAccount(
            context,
            title: 'To which account?',
            chosen: entry.toAccount,
            except: entry.account,
            onChoose: (name) => save(entry.copyWith(toAccount: name), 'Account changed'),
          ),
        ),
      if (entry.kind == EntryKind.spent)
        ListRow(
          icon: AppIcon.people,
          name: 'Paid back by friends',
          detail: entry.paidBack == 0 ? 'Nothing yet' : showTaka(entry.paidBack),
          hasArrow: true,
          onTap: () => openFullPage(
            context,
            AskAmount(
              title: 'Paid back for ${entry.shownName}',
              start: entry.paidBack == 0 ? null : entry.paidBack,
              mayBeZero: true,
              most: entry.wholeAmount,
              help: (typed) => (typed ?? 0) > entry.wholeAmount
                  ? 'That’s more than the ${showTaka(entry.wholeAmount)} you paid.'
                  : 'Your spending goes down by this much.',
              onSave: (back) =>
                  save(entry.copyWith(paidBack: back), back == 0 ? 'Nothing paid back' : '${showTaka(back)} taken off'),
            ),
          ),
        ),
      ListRow(
        icon: AppIcon.tag,
        name: 'Labels',
        detail: entry.labels.isEmpty ? 'Such as a trip' : entry.labels.join(', '),
        hasArrow: true,
        onTap: () => askLabel(context, [entry.id]),
      ),
      ListRow(
        icon: AppIcon.note,
        name: 'Note',
        detail: entry.note.isEmpty ? 'Add a note' : entry.note,
        hasArrow: true,
        onTap: () => openFullPage(
          context,
          AskWords(
            title: 'Note',
            help: 'Only you can see it.',
            hint: 'What was this for?',
            start: entry.note,
            mayBeEmpty: true,
            onSave: (note) => save(entry.copyWith(note: note), note.isEmpty ? 'Note removed' : 'Note saved'),
          ),
        ),
      ),
    ];
  }

  /// Null for an account that has none or was removed.
  Widget? _logo(BuildContext context, String? name) {
    final account = name == null ? null : MoneyScope.of(context).now.accountCalled(name);
    return account?.logo == null ? null : AccountIcon(account!);
  }

  List<Widget> _aboutInterest(BuildContext context, Entry entry) {
    final money = MoneyScope.of(context).now;
    if (money.isInterestPaid(entry)) {
      return [
        ListCard(
          children: [
            const CardHeading('Interest you paid'),
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Paragraph(
                'It counts as spending, because the money is gone. Paying the full card bill on time avoids it.',
                color: Look.of(context).quietInk,
              ),
            ),
          ],
        ),
      ];
    }
    final isApart = money.isKeptApart(entry);
    // Halal profit keeps the switch, so a wrong tap can be put right here too.
    if (!isApart && !(money.isHalal && entry.interest == Interest.added)) return const [];
    return [
      ListCard(
        children: [
          CardHeading(isApart ? 'Not in your income' : 'Counted as income'),
          if (isApart)
            ListRow(
              icon: AppIcon.gift,
              name: 'Interest to give away',
              detail: money.leftToGive > 0 ? 'Still in your balance' : 'All given away',
              needsAnswer: money.leftToGive > 0,
              hasArrow: true,
              onTap: () => openPage(context, const GiveAwayPage()),
            ),
          if (money.accountCalled(entry.account) case final account?)
            IslamicSwitch(account, name: '${account.name} is an Islamic account'),
        ],
      ),
    ];
  }

  /// Turns spending into a move between own accounts, or back.
  Widget _otherKind(BuildContext context, Entry entry) {
    if (entry.kind == EntryKind.moved) {
      return ListRow(
        icon: AppIcon.swap,
        name: 'This was spending',
        detail: 'Count it in your totals',
        hasArrow: true,
        onTap: () => _save(context, entry, entry.asSpending(category: 'Other'), 'Counted as spending'),
      );
    }
    return ListRow(
      icon: AppIcon.swap,
      name: 'I moved this between my accounts',
      detail: 'Don’t count it as spending',
      hasArrow: true,
      onTap: () => askAccount(
        context,
        title: 'To which account?',
        except: entry.account,
        onChoose: (name) => _save(
          context,
          entry,
          entry.copyWith(kind: EntryKind.moved, category: 'Transfer', toAccount: name, paidBack: 0),
          'No longer counted as spending',
        ),
      ),
    );
  }

  void _save(BuildContext context, Entry old, Entry changed, String notice) {
    final store = MoneyScope.read(context);
    store.change(store.now.withChanged(old, changed), notice: notice);
  }
}

/// The messages an entry was read from, so the person can check it.
class _SourceCard extends StatelessWidget {
  const _SourceCard(this.entry);

  final Entry entry;

  @override
  Widget build(BuildContext context) {
    final source = entry.source;
    final (title, text) = switch (source) {
      EntrySource.typed => ('You added this yourself', 'If its message arrives later, the two become one entry.'),
      EntrySource.noMessage => (
        'Where this came from',
        'No message came for this. Sumbeam noticed your balance had changed.',
      ),
      EntrySource.emailAndSms => ('One entry from 2 messages', ''),
      _ => ('Where this came from', ''),
    };
    final read = '${showTaka(entry.wholeAmount)}, ${entry.shownName}';
    final hasProof = entry.messages.isNotEmpty;
    final see = hasProof ? () => openPage(context, WhyPage.entry(entry)) : null;
    return ListCard(
      children: [
        CardHeading(title),
        if (source == EntrySource.email || source == EntrySource.emailAndSms)
          ListRow(
            icon: AppIcon.mail,
            name: 'Email about ${entry.account}',
            detail: hasProof ? 'See what Sumbeam read in it' : read,
            hasArrow: hasProof,
            onTap: see,
          ),
        if (source == EntrySource.sms || source == EntrySource.emailAndSms)
          ListRow(
            icon: AppIcon.message,
            name: 'SMS about ${entry.account}',
            detail: hasProof ? 'See what Sumbeam read in it' : read,
            hasArrow: hasProof,
            onTap: see,
          ),
        if (text.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Paragraph(text, color: Look.of(context).quietInk),
          ),
        if (source == EntrySource.emailAndSms)
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 8),
            child: BigButton('Not the same, split them', isMain: false, onTap: () => _split(context)),
          ),
      ],
    );
  }

  void _split(BuildContext context) {
    final store = MoneyScope.read(context);
    final money = store.now;
    final (fromEmail, fromSms) = (
      entry.copyWith(source: EntrySource.email),
      entry.copyWith(id: money.newId, source: EntrySource.sms),
    );
    store.change(money.withChanged(entry, fromEmail).withEntryOnly(fromSms), notice: 'Split into two entries');
  }
}
