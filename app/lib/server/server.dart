import 'dart:typed_data';

import '../money/account.dart';
import '../money/money_store.dart';
import '../money/my_money.dart';
import '../kept/move_step.dart';
import '../recovery/locked_key.dart';
import '../sync/hand_over.dart';
import '../settings/settings.dart';
import '../settings/signed_in_phone.dart';
import '../why/why_message.dart';
import 'email_start.dart';

/// Everything the app asks of our server. The screens only know this list, never how it is done,
/// so tests and the made-up app can answer in the server's place.
abstract interface class Server {
  /// Whether this phone is signed in already.
  bool get isSignedIn;

  /// Whether the person started without an account, so everything stays on this device (P3).
  bool get isGuest;

  /// Only the iPhone, Mac and Android apps offer it. The web always needs an account.
  bool get mayStartAsGuest;

  /// Starts without an account. Signing in later keeps everything on this device.
  Future<void> startAsGuest();

  /// From now on, saves every change in [store] and shows there what is new. [onSignInEnded] is called when this phone
  /// was signed out from elsewhere.
  void follow(MoneyStore store, {required void Function(String because) onSignInEnded});

  /// The ways to sign in that work today. Email always does.
  Future<Set<SignIn>> waysIn();

  /// Emails a 6-digit code. With [forThisAccount] the email becomes one more way into the account that is open.
  Future<void> sendCode(String email, {bool forThisAccount = false});
  Future<SignedIn> checkCode(String email, String code, {bool forThisAccount = false});

  /// Opens Apple's or Google's own page. In the web app, its answer loads Sumbeam again from the start, and
  /// [finishSignIn] takes it from there. Null when the person came back without signing in.
  Future<SignedIn?> signInWith(SignIn way);

  /// Whether the person is just back from signing in on such a page.
  bool get isBackFromSignIn;

  /// Null when [isBackFromSignIn] is false.
  Future<SignedIn?> finishSignIn();

  /// Adds Apple or Google as one more way into the account that is open. True once it is connected. In the web app,
  /// Sumbeam loads again from the start, and [finishConnecting] tells how it went.
  Future<bool> connect(SignIn way);

  /// Null when the person isn't just back from connecting.
  Future<({SignIn way, String? problem})?> finishConnecting();

  /// Apple or Google no longer opens this account.
  Future<void> disconnect(SignIn way);

  /// Opens Google's own page, which asks whether Sumbeam may read the person's email. In the web app, Google's answer
  /// loads Sumbeam again from the start, and [finishGmail] takes it from there.
  ///
  /// Someone new can say how far back it reads. It is 90 days otherwise.
  Future<GmailAnswer> connectGmail({StartChoice? start});

  /// Null when the person isn't just back from Google's page.
  Future<GmailAnswer?> finishGmail();

  /// From which day emails are read. Null when Gmail isn't connected.
  Future<EmailStart?> emailStart();

  /// About how many older emails this choice would read. The [day] only counts for a day the person picked.
  Future<int> olderEmails(StartChoice choice, DateTime day);

  /// Reads from this day on. The server goes through the older emails by itself, and [catchUp] makes it start at once.
  Future<EmailStart> readEmailsFrom(StartChoice choice, DateTime day);

  /// Reads the emails from this day on once more, for ones that were missed. Saved ones are skipped, so nothing counts
  /// twice. Call [catchUp] next to start at once.
  Future<EmailStart> readAgain(DateTime day);

  /// The key that lets the person's old Shortcut add messages. It can't open the account.
  Future<String> newSmsKey();

  /// Whether the old Shortcut, which sends SMS to our server with a key, ever sent one.
  Future<bool> hadOldShortcut();

  /// Waits for the next SMS and gives the account it is about, or null when nothing came for a while.
  Future<Account?> firstSms();

  /// Reads one SMS the person pasted and gives its account, or null when it isn't about money.
  Future<Account?> readPasted(String sms);

  /// What to show when Sumbeam opens. It may be what this phone kept, so call [catchUp] next.
  Future<MyMoney> open();

  /// Everything the server keeps for this person.
  Future<MyMoney> loadMoney();

  /// Shows what arrived while Sumbeam was closed. Call it whenever the tabs are opened or come back.
  ///
  /// With [isFirst] it reads the older emails of someone who just connected Gmail, and adds every account it finds.
  /// That takes a few minutes, and goes on where it stopped if Sumbeam is closed. True once it is done.
  Future<bool> catchUp({bool isFirst = false});

  /// The message with this id, and what was used of it.
  Future<WhyMessage> why(String message);

  /// Tries [password] on the card's locked bill files (CC18), and keeps it on this phone when it opens one.
  Future<bool> openBills(String card, String password);

  /// Forgets the card's bill password. The statements already opened stay.
  Future<void> forgetBillPassword(String card);

  /// A statement's PDF, and the password that opens it. Null when it is gone.
  Future<({Uint8List pdf, String? password})?> statementPdf(String statement);

  /// Where this account is open, the latest first.
  Future<List<SignedInPhone>> phones();

  /// Signs out another phone, such as a lost one.
  Future<void> signOutPhone(String id);

  /// Saves what still waits, and then signs out. With [evenIfUnsaved] it doesn't wait for that. A guest's data is
  /// deleted, because nothing else keeps it.
  Future<void> signOut({bool evenIfUnsaved = false});

  /// Emails a 6-digit code to the account's own address, and gives that address. Deleting the account needs it.
  Future<String> sendDeleteCode();

  /// Removes everything the server keeps for this person, and ends the Gmail access. Only with the code from
  /// [sendDeleteCode], so a stolen sign-in can't.
  Future<void> deleteAccount(String email, String code);

  /// Keeps the data key, locked with the person's way back in, on our server, which can't open it (G15). A new device
  /// takes it from there when no other device is at hand.
  Future<void> keepWayBack(LockedKey locked);

  /// Whether this device syncs with the person's other devices.
  Future<bool> isSyncing();

  /// Turns syncing on or off for this device. On, it sends everything at once, locked so only the person's devices can
  /// read it.
  Future<void> syncAcrossDevices({required bool on});

  /// Turns sync off on every device and deletes the locked copy from our server (P11). Everything stays on each device.
  /// A [ServerProblem] means nothing was deleted and sync is still on.
  Future<void> stopSyncEverywhere();

  /// Everything a backup file holds (P12), still open. `backup/backup_file.dart` locks it.
  Future<Map<String, Object?>> backUp();

  /// Whether this device is still empty, so a backup file writes over nothing.
  Future<bool> keepsNothing();

  /// Fills this empty device with what [backUp] gave. Someone who isn't signed in becomes a guest.
  Future<void> bringBack(Map<String, Object?> backup);

  /// Whether another device has to add this one first, because the person syncs already with their own data key.
  Future<bool> needsAdding();

  /// Looks once whether a device already in has sent the data key to [device]. True once it is here, and this device
  /// syncs.
  Future<bool> tookKey(NewDevice device);

  /// Sends the data key to the new device that showed [request] in its QR code.
  Future<void> addDevice(AddRequest request);

  /// The data key, locked with the person's way back in, as kept on our server. Null when there is none.
  Future<LockedKey?> lockedWayBack();

  /// Uses [dataKey], opened with the way back in, on this device, and starts syncing.
  Future<void> useDataKey(List<int> dataKey);

  /// Whether the one-time move from our server can start: only on a device that keeps everything itself, and keeps
  /// none of the person's data yet.
  Future<bool> canMoveHere();

  /// The one-time move of the person's data from our server onto this device (`docs/live-system.md`, step 4).
  /// [onPart] hears each part as it starts. Null when [isCancelled] said so: then nothing is kept.
  Future<({int entries, int accounts})?> moveHere({void Function(MovePart part)? onPart, bool Function()? isCancelled});
}

/// The server said no, or can't be reached. [message] is ready to show.
class ServerProblem implements Exception {
  const ServerProblem(this.message);

  static const noInternet = ServerProblem('That didn’t work. Check your internet and try again.');

  final String message;

  /// Whether the same request may work in a while, because nothing is wrong with it.
  bool get canTryLater => identical(this, noInternet);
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
