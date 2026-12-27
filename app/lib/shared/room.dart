import 'package:flutter/widgets.dart';

/// How much room the window has. It decides where the menu is and whether a page opens beside its list.
enum Room {
  /// The bottom bar, and one page at a time.
  phone,

  /// A narrow menu with icons on the left.
  tablet,

  /// A menu with names on the left.
  computer;

  bool get isWide => this != phone;

  /// The space at the left and right of a page.
  double get sides => this == computer ? 28 : 20;

  static Room forWindow(Size window) {
    // A phone held sideways is wide too, but far too low for lists beside each other.
    if (window.width < 740 || window.height < 480) return phone;
    return window.width < 1200 ? tablet : computer;
  }

  /// Where nothing says otherwise, such as in the setup, everything is laid out for a phone.
  static Room of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<RoomScope>()?.room ?? Room.phone;
}

/// Hands the [Room] to every page, and to the small windows above them.
class RoomScope extends InheritedWidget {
  const RoomScope({super.key, required this.room, required this.isComputer, required super.child});

  final Room room;

  /// Whether Sumbeam runs on a computer. A large tablet has as much room, but no number keys of its own.
  final bool isComputer;

  /// Large number keys on the screen are only in the way where a real keyboard is.
  static bool hasNumberKeys(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<RoomScope>();
    return scope != null && scope.isComputer && scope.room.isWide;
  }

  /// "computer", "tablet" or "phone", for a sentence such as "Your entries leave this computer".
  static String deviceName(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<RoomScope>();
    if (scope == null) return 'phone';
    return scope.isComputer ? 'computer' : (scope.room.isWide ? 'tablet' : 'phone');
  }

  @override
  bool updateShouldNotify(RoomScope old) => old.room != room || old.isComputer != isComputer;
}
