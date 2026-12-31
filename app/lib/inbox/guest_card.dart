import 'package:flutter/widgets.dart';

import '../lock/kept_on_phone.dart';
import '../lock/lock.dart';
import '../look/icons.dart';
import '../look/tone.dart';
import '../money/my_money.dart';
import '../server/server_scope.dart';
import '../settings/add_account_page.dart';
import '../shared/room.dart';
import 'todo_card.dart';

const _sinceName = 'guest-since', _askedName = 'guest-reminded';

/// Remembers the day a guest started, for [guestCard].
void markGuestStart(KeptOnPhone kept, DateTime today) => kept.write(_sinceName, today.toIso8601String());

/// Once, a guest is reminded that an account keeps their entries: after 30 entries, or 14 days. It doesn't count as
/// waiting, because nothing is wrong.
Widget? guestCard(BuildContext context, MyMoney money, {required VoidCallback onAnswered}) {
  final kept = LockScope.of(context).kept;
  if (!ServerScope.of(context).isGuest || kept.read(_askedName) != null) return null;
  final since = DateTime.tryParse(kept.read(_sinceName) ?? '');
  final isTime = money.entries.length >= 30 || (since != null && money.today.difference(since).inDays >= 14);
  if (!isTime) return null;
  void done() {
    kept.write(_askedName, 'yes');
    onAnswered();
  }

  return TodoCard(
    icon: AppIcon.person,
    title: 'Add an account to sync',
    detail: 'If this ${RoomScope.deviceName(context)} is lost, so are your entries',
    isOpen: false,
    openLabel: 'Add an account',
    onOpen: () => openAddAccount(context),
    buttons: [
      TodoButton(
        'Add an account',
        icon: AppIcon.person,
        tone: Tone.moved,
        onTap: () {
          done();
          openAddAccount(context);
        },
      ),
      TodoButton('Not now', icon: AppIcon.close, onTap: done),
    ],
  );
}
