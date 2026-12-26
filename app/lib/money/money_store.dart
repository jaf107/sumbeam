import 'package:flutter/widgets.dart';

import 'my_money.dart';

/// Holds the person's money while the app is open. Screens read [now], and every change goes through [change].
///
/// A ChangeNotifier tells everyone who listens to draw again. When the server is connected, this is the one
/// place that has to know about it.
class MoneyStore extends ChangeNotifier {
  MoneyStore(this._now);

  MyMoney _now;
  MyMoney? _before;
  String? _notice;

  MyMoney get now => _now;

  /// What just happened, shown in a bar at the bottom.
  String? get notice => _notice;
  bool get canUndo => _before != null;

  /// Leave [notice] out when the screen already shows what happened, or asks something next.
  void change(MyMoney next, {String? notice}) {
    _before = notice == null ? null : _now;
    _now = next;
    _notice = notice;
    notifyListeners();
  }

  /// Tells something without changing anything.
  void say(String notice) {
    _before = null;
    _notice = notice;
    notifyListeners();
  }

  void undo() {
    _now = _before ?? _now;
    clearNotice();
  }

  void clearNotice() {
    _before = null;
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
