import '../money/account.dart';
import '../money/my_money.dart';
import '../settings/settings.dart';

/// Everything the app asks of our server. The screens only know this list, never how it is done,
/// so tests and the made-up app can answer in the server's place.
abstract interface class Server {
  /// The ways to sign in that work today.
  Set<SignIn> get waysIn;

  /// Emails a 6-digit code. With [forThisAccount] the email becomes one more way into the account that is open.
  Future<void> sendCode(String email, {bool forThisAccount = false});
  Future<SignedIn> checkCode(String email, String code, {bool forThisAccount = false});

  /// Opens Apple's or Google's own page.
  Future<SignedIn> signInWith(SignIn way);

  /// Opens Google's own page, which asks whether Sumbeam may read the person's email.
  Future<GmailAnswer> connectGmail();

  /// Reads the last 90 days, and tells how far it is.
  Stream<EmailProgress> readEmails();

  /// The key that lets the person's Shortcut add messages. It can't open the account.
  Future<String> newSmsKey();

  /// Waits for the first SMS and gives the account it is about, or null when nothing came for a while.
  Future<Account?> firstSms();

  /// Reads one SMS the person pasted and gives its account, or null when it isn't about money.
  Future<Account?> readPasted(String sms);

  /// Everything the server keeps for this person.
  Future<MyMoney> loadMoney();

  Future<void> signOut();

  /// Removes everything the server keeps for this person, and ends the Gmail access.
  Future<void> deleteAccount();
}

/// The server said no, or can't be reached. [message] is ready to show.
class ServerProblem implements Exception {
  const ServerProblem(this.message);

  static const noInternet = ServerProblem('That didn’t work. Check your internet and try again.');

  final String message;
}

class SignedIn {
  const SignedIn({required this.isNew, this.hasGmail = false, this.justConnected});

  /// Whether this is a new account.
  final bool isNew;

  /// Whether Gmail still works for someone who came back.
  final bool hasGmail;

  /// Set when a new way in had the same email as the account, so it was added to it.
  final SignIn? justConnected;
}

enum GmailAnswer { allowed, refused }

/// How far reading the emails is.
class EmailProgress {
  const EmailProgress({required this.found, required this.backTo, this.share = 0});

  /// Transactions so far.
  final int found;

  /// The earliest day it has reached.
  final DateTime backTo;

  /// From 0 to 1. At 1 it is done.
  final double share;
}
