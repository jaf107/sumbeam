import 'server.dart';

/// The iPhone app gets its own way to open Google's page when it is made.
Future<void> openGooglePage(Uri address) async =>
    throw const ServerProblem('Connect Gmail in the web app for now. It then works here too.');

Map<String, String> takeGoogleAnswer() => const {};
