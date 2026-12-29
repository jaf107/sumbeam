import 'package:flutter/widgets.dart';

import 'my_money.dart';

/// Holds the person's money while the app is open. Screens read [now], and every change goes through [change].
///
/// A ChangeNotifier tells everyone who listens to draw again. The server listens too, through [onChange], so no
/// screen has to think about saving.
class MoneyStore extends ChangeNotifier {
  MoneyStore(this._now);

  MyMoney _now;
  MyMoney? _before;
  String? _notice;
  VoidCallback? _yes;

  /// Called after the person changed something, Undo included. The server saves it.
  void Function(MyMoney before, MyMoney after)? onChange;

  MyMoney get now => _now;

  bool _isUpdating = false;

  /// Whether the person's emails are being read for the first time, so the amounts still grow.
  bool get isUpdating => _isUpdating;
  set isUpdating(bool isUpdating) {
    if (isUpdating == _isUpdating) return;
    _isUpdating = isUpdating;
    notifyListeners();
  }

  /// What just happened, shown in a bar at the bottom.
  String? get notice => _notice;
  bool get canUndo => _before != null;

  /// What a "Yes" beside the [notice] does, when the notice asks something.
  VoidCallback? get yes => _yes;

  /// Leave [notice] out when the screen already shows what happened, or asks something next.
  void change(MyMoney next, {String? notice, VoidCallback? yes}) {
    final before = _now;
    _before = notice == null ? null : before;
    _now = next;
    _notice = notice;
    _yes = notice == null ? null : yes;
    notifyListeners();
    if (!identical(before, next)) onChange?.call(before, next);
  }

  /// Shows what the server has. Nobody changed anything, so there is nothing to save, and an older Undo is over.
  void show(MyMoney money) {
    _now = money;
    clearNotice();
  }

  /// Tells something without changing anything.
  void say(String notice) {
    _before = null;
    _yes = null;
    _notice = notice;
    notifyListeners();
  }

  void undo() {
    final undone = _now;
    _now = _before ?? _now;
    clearNotice();
    if (!identical(undone, _now)) onChange?.call(undone, _now);
  }

  void clearNotice() {
    _before = null;
    _yes = null;
    _notice = null;
    notifyListeners();
  }
}

/// Lets every widget below find the store. Reading it with [of] also redraws the widget after each change.
class MoneyScope extends InheritedNotifier<MoneyStore> {
  const MoneyScope({super.key, required MoneyStore store, required super.child}) : super(notifier: store);

  static MoneyStore of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<MoneyScope>()!.notifier!;

  /// For use after a tap, where nothing needs to be drawn again.
  static MoneyStore read(BuildContext context) => context.getInheritedWidgetOfExactType<MoneyScope>()!.notifier!;
}
