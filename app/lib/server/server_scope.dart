import 'package:flutter/widgets.dart';

import 'server.dart';

/// Lets every page below it reach the server, and leave after signing out.
class ServerScope extends InheritedWidget {
  const ServerScope({super.key, required this.server, required this.onSignedOut, required super.child});

  final Server server;

  /// Call this after signing out or deleting the account.
  final VoidCallback onSignedOut;

  static Server of(BuildContext context) => _scope(context).server;

  static void leave(BuildContext context) => _scope(context).onSignedOut();

  static ServerScope _scope(BuildContext context) => context.getInheritedWidgetOfExactType<ServerScope>()!;

  @override
  bool updateShouldNotify(ServerScope old) => false;
}
