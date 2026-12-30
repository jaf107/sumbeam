import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../money/account.dart';
import '../money/card_picture.dart';
import '../money/card_limit.dart';
import '../money/changes.dart';
import '../money/money_store.dart';
import '../money/taka.dart';
import '../shared/account_icon.dart';
import '../shared/choice_sheet.dart';
import '../shared/link_button.dart';
import '../shared/open_page.dart';
import '../shared/same_height.dart';
import '../shared/small_parts.dart';
import '../shared/tap_area.dart';
import '../shared/typing_page.dart';
import '../why/why_page.dart';
import 'card_face.dart';
import 'card_limit_page.dart';
import 'card_photos.dart';
import 'card_picture_page.dart';
import 'known_names.dart';
import 'name_picker.dart';

/// Changes an account's name or kind, or merges it into another one when the same account is there twice.
class EditAccount extends StatefulWidget {
  const EditAccount(this.account, {super.key});

  final Account account;

  @override
  State<EditAccount> createState() => _EditAccountState();
}

class _EditAccountState extends State<EditAccount> {
  late final _name = TextEditingController(text: widget.account.name);
  final _card = TextEditingController();
  late AccountKind _kind = widget.account.kind;

  Account get _account => widget.account;

  @override
  void dispose() {
    _name.dispose();
    _card.dispose();
    super.dispose();
  }

  void _save() {
    final store = MoneyScope.read(context);
    final name = accountName(_kind, _name, _card);
    if (name != _account.name || _kind != _account.kind) {
      store.change(
        store.now.withEdited(_account, name: name, kind: _kind),
        notice:
            'Saved. New ${_account.allFound.emails == 0 && _account.allFound.sms > 0 ? 'SMS' : 'emails'} won’t change it.',
      );
    }
    Navigator.pop(context);
  }

  /// "৳5,00,000", "৳3,80,000 and $1,000", or "Not typed".
  static String _limitText(CardLimit? limit) {
    final parts = [
      if (limit?.taka case final taka?) showTaka(taka),
      if (limit?.dollar case final dollar?) showDollars(dollar),
    ];
    return parts.isEmpty ? 'Not typed' : parts.join(' and ');
  }

  void _askToMerge(List<Account> others) => showSheet(
    context,
    title: 'Which one is it the same as?',
    text:
        'Everything in ${_account.name} moves there, and new messages about it follow. '
        'The one you pick keeps its name.',
    content: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        ListCard(
          children: [
            for (final (i, other) in others.indexed)
              ListRow(
                picture: AccountIcon(other),
                name: other.name,
                detail: other.whichOne,
                hasLine: i > 0,
                onTap: () {
                  Navigator.pop(sheet);
                  _merge(other);
                },
              ),
          ],
        ),
        LinkButton('Cancel', onTap: () => Navigator.pop(sheet)),
      ],
    ),
  );

  void _merge(Account into) {
    final store = MoneyScope.read(context);
    store.change(store.now.withMerged(_account, into: into), notice: '${_account.name} is now part of ${into.name}');
    Navigator.pop(context);
  }

  void _separate(Account part) {
    final store = MoneyScope.read(context);
    final next = store.now.withSeparated(_account, part);
    store.change(next, notice: '${next.accounts.last.name} is on its own again');
    Navigator.pop(context);
  }

  /// The same bank comes first.
  int _byLikeness(Account a, Account b) {
    String bank(Account account) => account.ownLogo?.name ?? account.name.toLowerCase().split(' ').first;
    int rank(Account account) => bank(account) == bank(_account) ? 0 : 1;
    return rank(a) - rank(b);
  }

  static const _chosenName = 'New messages won’t change the name you chose.';
  static const _takenName = 'You already have an account with this name.';
  static const _number = 'Take out the number. Just a name is enough.';

  /// Where the name it has now comes from.
  String get _aboutOldName {
    final found = _account.found;
    if (found.text.isEmpty || _account.firstName.isNotEmpty) return _chosenName;
    final from = found.emails > 0 ? 'the address its emails come from' : 'who sends its SMS';
    return 'We took this from $from. If you change it, new messages won’t change it back.';
  }

  String _aboutKind(AccountKind kind) {
    final amount = _account.amount;
    final hasFlipped = _account.isCard != (kind == AccountKind.card);
    if (hasFlipped && amount != null && amount > 0) {
      final next = _account.allFound.text.isEmpty
          ? 'Add its amount after this.'
          : 'Its new amount comes from your messages. If they don’t say, you can add it.';
      return _account.isCard
          ? 'It moves to “You have”, and ${showTaka(amount)} is no longer owed. $next'
          : 'It moves to “You owe”, and ${showTaka(amount)} is no longer yours. $next';
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final name = accountName(_kind, _name, _card);
    final accounts = MoneyScope.of(context).now.accounts;
    final isTaken = accounts.any((a) => a.name != _account.name && a.name.toLowerCase() == name.toLowerCase());
    final number = hasNumber(name);
    // Cash is in no message, so it is never there twice.
    final others = [
      if (_account.kind != AccountKind.cash)
        for (final other in accounts)
          if (other.name != _account.name && other.kind != AccountKind.cash) other,
    ];
    mergeSort(others, compare: _byLikeness);
    Widget caption(String text) => Text(text, style: wordsStyle(context, WordSize.small, color: look.quietInk));
    return TypingPage(
      saveName: 'Save',
      onSave: name.isEmpty || isTaken || number ? null : _save,
      children: [
        Semantics(
          header: true,
          child: const ShrinkToFit(child: Words('Edit this account', size: WordSize.title, heavy: true)),
        ),
        _FoundCard(_account, onSeparate: _separate),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            const Words('What is it?', heavy: true),
            KindButtons(current: _kind, onChoose: (kind) => setState(() => _kind = kind)),
            // Says what a new kind does to its amount. Room for the longest, so another choice moves nothing.
            Semantics(
              liveRegion: true,
              child: SameHeight(
                index: _kind.index,
                children: [for (final kind in AccountKind.values) caption(_aboutKind(kind))],
              ),
            ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            NamePicker(kind: _kind, name: _name, card: _card, onChanged: () => setState(() {})),
            SameHeight(
              index: number
                  ? 3
                  : isTaken
                  ? 0
                  : name == _account.name
                  ? 1
                  : 2,
              children: [caption(_takenName), caption(_aboutOldName), caption(_chosenName), caption(_number)],
            ),
          ],
        ),
        if (_account.isCard)
          // Faint while another kind is chosen, so nothing below moves.
          Opacity(
            opacity: _kind == AccountKind.card ? 1 : 0.4,
            child: IgnorePointer(
              ignoring: _kind != AccountKind.card,
              child: ListCard(
                children: [
                  ListRow(
                    icon: AppIcon.card,
                    name: 'Card limit',
                    detail: _limitText(MoneyScope.of(context).now.accountCalled(_account.name)?.limit),
                    hasLine: false,
                    hasArrow: true,
                    onTap: () => openFullPage(context, CardLimitPage(_account.name)),
                  ),
                  if (MoneyScope.of(context).now.accountCalled(_account.name) case final card?)
                    ListRow(
                      picture: SizedBox(width: 38, child: Center(child: CardFace(card, width: 38))),
                      name: 'Card picture',
                      detail: switch (shownPicture(card, hasPhoto: CardPhotosScope.of(context).of(card) != null)) {
                        PictureKind.bank => 'Bank’s picture',
                        PictureKind.drawn => 'Drawn card',
                        PictureKind.photo => 'My photo',
                      },
                      hasArrow: true,
                      onTap: () => openPage(context, CardPicturePage(_account.name)),
                    ),
                ],
              ),
            ),
          ),
        if (others.isNotEmpty)
          ListCard(
            children: [
              ListRow(
                icon: AppIcon.swap,
                name: 'Merge with another account',
                detail: 'If this one is in your list twice',
                hasLine: false,
                hasArrow: true,
                onTap: () => _askToMerge(others),
              ),
            ],
          ),
      ],
    );
  }
}

/// Where the account comes from. After a merge it lists every number, and each can go back to being on its own.
class _FoundCard extends StatelessWidget {
  const _FoundCard(this.account, {required this.onSeparate});

  final Account account;
  final void Function(Account part) onSeparate;

  @override
  Widget build(BuildContext context) {
    if (account.merged.isEmpty) {
      final found = account.found.text;
      final isSms = account.found.sms > 0 && account.found.emails == 0;
      final see = _seeing(context, account);
      return ListCard(
        children: [
          found.isEmpty
              ? ListRow(
                  icon: AppIcon.note,
                  name: 'You added this one',
                  detail: account.kind == AccountKind.cash ? 'Cash is in no message' : 'No message is about it yet',
                  hasLine: false,
                )
              : ListRow(
                  icon: isSms ? AppIcon.message : AppIcon.mail,
                  name: 'Found in $found',
                  detail: [
                    if (account.endingText.isNotEmpty) account.endingText,
                    if (see != null) 'See the ${isSms ? 'SMS' : 'email'} behind it',
                  ].join('. '),
                  hasArrow: see != null,
                  onTap: see,
                  hasLine: false,
                ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        ListCard(children: [for (final (i, part) in account.parts.indexed) _row(context, part, isFirst: i == 0)]),
        Text(
          'New messages about any of these land in this account.',
          style: wordsStyle(context, WordSize.small, color: Look.of(context).quietInk),
        ),
      ],
    );
  }

  /// Null when there is no message to show.
  VoidCallback? _seeing(BuildContext context, Account part) =>
      part.found.messages.isEmpty ? null : () => openFullPage(context, WhyPage.account(account, part));

  Widget _row(BuildContext context, Account part, {required bool isFirst}) {
    final found = part.found.text;
    final digits = part.endings.isEmpty ? part.name : 'Ending ${part.endings.join(' and ')}';
    final row = ListRow(
      icon: found.isEmpty
          ? AppIcon.note
          : part.found.emails > 0
          ? AppIcon.mail
          : AppIcon.message,
      name: digits,
      // Two banks can end in the same digits, so its own name helps too.
      detail: [
        if (!isFirst && part.endings.isNotEmpty) part.name,
        found.isEmpty ? 'No messages yet' : found,
      ].join(', '),
      hasLine: false,
      hasArrow: part.found.messages.isNotEmpty,
      onTap: _seeing(context, part),
    );
    if (isFirst) return row;
    final look = Look.of(context);
    final separate = TapArea(
      onTap: () => onSeparate(part),
      label: 'Separate $digits',
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: look.box(look.tint),
        child: const Words('Separate', heavy: true),
      ),
    );
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: look.line)),
      ),
      // Below each other when the text is large.
      child: hasLargeText(context)
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [row, separate, const SizedBox(height: 10)],
            )
          : Row(
              spacing: 8,
              children: [
                Expanded(child: row),
                separate,
              ],
            ),
    );
  }
}
