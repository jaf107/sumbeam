import 'dart:async';

import 'package:flutter/foundation.dart';

import '../lock/kept_on_phone.dart';
import '../money/money_store.dart';
import '../money/my_money.dart';
import '../money/quiet.dart';
import '../settings/settings.dart';
import 'phone_reminders.dart';
import 'reminder_list.dart';

/// Plans the reminders again whenever bills, expected money, answers or the switches change. Ones that no longer apply
/// are taken back.
class KeepReminders {
  KeepReminders(this._store, this._phone, this._kept, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now {
    _store.addListener(update);
    update();
  }

  static const _askedName = 'reminders-asked';

  /// The quiet spells this phone told about already, one `Quiet.spell` a line, so a restart doesn't tell again.
  static const _toldName = 'quiet-told';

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
    _tellQuiet(_store.now);
    final next = remindersFor(_store.now, _clock());
    if (_planned != null && listEquals(next, _planned)) return;
    _planned = next;
    unawaited(_phone.plan(next).catchError((Object _) {}));
  }

  /// Once for each quiet spell of a bank (C19, N21), only with its switch on. A spell the person answered isn't in
  /// [QuietSources.quietSources], so it never comes. A spell with a reminder planned for its day counts as told, so
  /// opening Sumbeam that day doesn't tell it twice. A message before that day makes a new spell, and the old one is
  /// forgotten. Only spells quiet now or planned are kept, so the list stays short.
  void _tellQuiet(MyMoney money) {
    final told = {...?_kept.read(_toldName)?.split('\n')}..remove('');
    final isOn = money.settings.notices.contains(NoticeAbout.bankQuiet);
    final quiet = money.quietSources(money.today);
    for (final one in quiet) {
      if (isOn && !told.contains(one.spell)) {
        unawaited(_phone.showNow(one.account.name, quietWords(one)).catchError((Object _) {}));
      }
    }
    final keep = {
      for (final one in quiet)
        if (isOn || told.contains(one.spell)) one.spell,
      if (isOn)
        for (final one in money.comingQuiet(money.today)) one.spell,
    };
    if (setEquals(keep, told)) return;
    keep.isEmpty ? _kept.remove(_toldName) : _kept.write(_toldName, keep.join('\n'));
  }

  void dispose() => _store.removeListener(update);
}
