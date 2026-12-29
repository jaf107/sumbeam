import 'dart:async';

import 'package:flutter/foundation.dart';

import '../lock/kept_on_phone.dart';
import '../money/money_store.dart';
import '../settings/settings.dart';
import 'phone_reminders.dart';
import 'reminder_list.dart';

/// Plans the reminders again whenever bills, expected money, answers or the switches change. Ones that no longer apply
/// are taken back.
class KeepReminders {
  KeepReminders(this._store, this._phone, this._kept, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now {
    _store.addListener(update);
    update();
    onThisPhone = this;
  }

  /// The one that runs, so a check elsewhere can call [bankWentQuiet]. Null on the web and in tests.
  static KeepReminders? onThisPhone;

  static const _askedName = 'reminders-asked';

  final MoneyStore _store;
  final PhoneReminders _phone;
  final KeptOnPhone _kept;
  final DateTime Function() _clock;
  List<Reminder>? _planned;

  /// The sheet comes once on each phone, whatever the answer was.
  bool get shouldAsk => _kept.read(_askedName) == null;

  /// After "Allow" on the sheet the system asks too. "Not now" only remembers that the sheet was there.
  Future<void> answered({required bool allow}) async {
    _kept.write(_askedName, allow ? 'allowed' : 'not now');
    if (!allow) return;
    await _phone.ask();
    _planned = null;
    update();
  }

  void update() {
    final next = remindersFor(_store.now, _clock());
    if (_planned != null && listEquals(next, _planned)) return;
    _planned = next;
    unawaited(_phone.plan(next).catchError((Object _) {}));
  }

  /// For the check that finds a bank whose messages stopped (C19, N21). Off unless the person turned it on.
  void bankWentQuiet(String bank) {
    if (!_store.now.settings.notices.contains(NoticeAbout.bankQuiet)) return;
    unawaited(_phone.showNow(bank, 'No messages from $bank lately. Sumbeam may be missing payments.'));
  }

  void dispose() {
    _store.removeListener(update);
    if (onThisPhone == this) onThisPhone = null;
  }
}
