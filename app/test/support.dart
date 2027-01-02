import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/backup/backup_file.dart';
import 'package:sumbeam/backup/backup_page.dart';
import 'package:sumbeam/backup/pick_backup.dart';
import 'package:sumbeam/backup/pick_file.dart';
import 'package:sumbeam/backup/save_backup.dart';
import 'package:sumbeam/shared/bottom_bar.dart';
import 'package:sumbeam/lock/face_unlock.dart';
import 'package:sumbeam/kept/move_here_page.dart';
import 'package:sumbeam/kept/move_step.dart';
import 'package:sumbeam/lock/unlock_once_page.dart';
import 'package:sumbeam/sync/add_device.dart';
import 'package:sumbeam/sync/new_device_page.dart';
import 'package:sumbeam/sync/scan_page.dart';
import 'package:sumbeam/app.dart';
import 'package:sumbeam/money/my_money.dart';
import 'package:sumbeam/look/looks.dart';
import 'package:sumbeam/look/words.dart';
import 'package:sumbeam/made_up/december.dart';
import 'package:sumbeam/made_up/made_up_server.dart';
import 'package:sumbeam/loading/limit_gap_question.dart';
import 'package:sumbeam/loading/read_money.dart';
import 'package:sumbeam/loading/rows.dart' show Tables;
import 'package:sumbeam/money/account.dart';
import 'package:sumbeam/money/card_limit.dart';
import 'package:sumbeam/money/changes.dart';
import 'package:sumbeam/money/expected.dart';
import 'package:sumbeam/money/monthly_bill.dart';
import 'package:sumbeam/money/days.dart';
import 'package:sumbeam/money/entry.dart';
import 'package:sumbeam/money/investment.dart';
import 'package:sumbeam/money/loans.dart';
import 'package:sumbeam/lock/kept_on_phone.dart';
import 'package:sumbeam/lock/lock.dart';
import 'package:sumbeam/look/icons.dart';
import 'package:sumbeam/server/server.dart';
import 'package:sumbeam/setup/device_kind.dart';
import 'package:sumbeam/setup/sign_in_pages.dart';
import 'package:sumbeam/setup/sms_setup.dart';
import 'package:sumbeam/recovery/locked_key.dart';
import 'package:sumbeam/recovery/way_back_page.dart';
import 'package:sumbeam/shared/open_page.dart';
import 'package:sumbeam/money/question.dart';
import 'package:sumbeam/money/source.dart';
import 'package:sumbeam/money/taka.dart';
import 'package:sumbeam/notify/phone_reminders.dart';
import 'package:sumbeam/notify/reminder_list.dart';

/// Loads the real fonts, since tests otherwise draw every letter as a box and nothing has its true width.
Future<void> loadFonts() async {
  for (final family in ['Manrope', 'Outfit', 'NotoSansBengali']) {
    final loader = FontLoader(family);
    for (final weight in ['Medium', 'Bold']) {
      loader.addFont(rootBundle.load('fonts/$family-$weight.ttf'));
    }
    await loader.load();
  }
}

/// Opens the app on a phone the size of an iPhone 14.
Future<void> openApp(
  WidgetTester tester, {
  MyMoney? data,
  LookName look = LookName.sumbeam,
  bool dark = false,
  Size size = const Size(390, 844),
  double textScale = 1,
  Lock? lock,
  DeviceKind device = DeviceKind.iphoneIcon,
  Server? server,

  /// Given, the sheet that asks about reminders comes first, as on a new phone.
  PhoneReminders? reminders,
}) async {
  tester.view
    ..physicalSize = size * 2
    ..devicePixelRatio = 2
    ..padding = device == DeviceKind.computer
        ? FakeViewPadding.zero
        : const FakeViewPadding(top: 47 * 2, bottom: 34 * 2);
  tester.platformDispatcher
    ..platformBrightnessTestValue = dark ? Brightness.dark : Brightness.light
    ..textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  final start = data ?? december;
  await tester.pumpWidget(
    SumbeamApp(
      server: server ?? MadeUpServer(speed: Duration.zero),
      device: device,
      lock: lock,
      data: start.copyWith(settings: start.settings.copyWith(look: look)),
      reminders: reminders,
    ),
  );
  await tester.pumpAndSettle();
}

/// Opens the app for someone who is new.
Future<void> openSetup(
  WidgetTester tester, {
  Server? server,
  DeviceKind device = DeviceKind.iphoneIcon,
  Size size = const Size(390, 844),
  double textScale = 1,
  bool dark = false,

  /// False stops before the first page's picture has played, for checking that it moves nothing.
  bool settle = true,
}) async {
  tester.view
    ..physicalSize = size * 2
    ..devicePixelRatio = 2
    ..padding = const FakeViewPadding(top: 47 * 2, bottom: 34 * 2);
  tester.platformDispatcher
    ..platformBrightnessTestValue = dark ? Brightness.dark : Brightness.light
    ..textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  await tester.pumpWidget(
    SumbeamApp(
      server: server ?? MadeUpServer(speed: Duration.zero),
      device: device,
    ),
  );
  if (settle) await tester.pumpAndSettle();
}

/// Finds something to tap the way a screen reader does.
Finder button(Pattern label) => find.bySemanticsLabel(label);

/// Acts as the Android app, which can't connect Gmail yet, until the test ends.
void androidApp() {
  mayConnectGmail = false;
  addTearDown(() => mayConnectGmail = true);
}

Finder words(String text) =>
    find.byWidgetPredicate((w) => (w is Words && w.text == text) || (w is Paragraph && w.text == text));

Future<void> tap(WidgetTester tester, Pattern label) async {
  // To the middle, since the top line and the bottom bar cover the edges.
  await Scrollable.ensureVisible(tester.element(button(label)), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(button(label));
  await tester.pumpAndSettle();
}

/// Goes back past Settings, the Inbox or Months, which hide the bottom bar on a phone, until the tabs can be tapped.
Future<void> backToTabs(WidgetTester tester) async {
  final bar = find.byType(BottomBar);
  while (bar.evaluate().isNotEmpty && bar.hitTestable().evaluate().isEmpty) {
    await tap(tester, 'Back');
  }
}

/// Scrolls down until it is there, since a long page only builds what is in sight.
Future<void> scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(finder, 150, scrollable: find.byType(Scrollable).last);
  await tester.pumpAndSettle();
}

/// Invented: ৳5,000 lent to a friend on 14 Dec, and ৳2,000 from the same friend today, which the Inbox asks about.
final lentToFriend = Entry(
  id: 'lent',
  kind: EntryKind.spent,
  day: day(2026, 12, 14),
  name: 'SAMPLE FRIEND',
  category: 'Not sorted',
  amount: taka(5000),
  account: 'bKash',
  source: EntrySource.sms,
  loan: Loan.lent,
);

final fromFriend = Entry(
  id: 'from friend',
  kind: EntryKind.income,
  day: december.today,
  name: 'SAMPLE FRIEND',
  category: 'Income',
  amount: taka(2000),
  account: 'bKash',
  source: EntrySource.sms,
);

/// December with the loan above, and its question in the Inbox. The money from the friend waits there.
final withLoan = december.copyWith(
  entries: [...december.entries, lentToFriend],
  questions: [
    ...december.questions,
    ...paybackQuestions([lentToFriend, fromFriend]),
  ],
);

final workCost = Entry(
  id: 'work cost',
  kind: EntryKind.spent,
  day: day(2026, 12, 18),
  name: 'SAMPLE HOTEL',
  category: 'Travel',
  amount: taka(3450),
  account: 'bKash',
  source: EntrySource.sms,
  loan: Loan.work,
);

final fromOffice = Entry(
  id: 'from office',
  kind: EntryKind.income,
  day: december.today,
  name: 'SAMPLE OFFICE LTD',
  category: 'Income',
  amount: taka(3450),
  account: 'bKash',
  source: EntrySource.sms,
);

/// December with a work cost the office pays back, and the office's payment waiting in the Inbox.
final withWorkCost = december.copyWith(
  entries: [...december.entries, workCost],
  questions: [
    ...december.questions,
    ...paybackQuestions([workCost, fromOffice]),
  ],
);

final empty = MyMoney(today: december.today, accounts: const [], entries: const []);

/// December with seven shops that have no category yet, so "Pick categories" is a step of the setup.
final withShopsToPick = december.copyWith(
  entries: [
    ...december.entries,
    for (var i = 0; i < 7; i++)
      Entry(
        id: 'pick $i',
        kind: EntryKind.spent,
        day: december.today,
        name: 'SAMPLE SHOP ${String.fromCharCode(65 + i)}',
        category: 'Not sorted',
        amount: taka(100 * (i + 1)),
        account: 'BRAC card',
        source: EntrySource.email,
      ),
  ],
);

Entry _abroad(String id, DateTime day, String name, int sar, [String category = 'Not sorted']) => Entry(
  id: id,
  kind: EntryKind.spent,
  day: day,
  name: name,
  category: category,
  amount: taka(sar * 32),
  account: 'BRAC card',
  source: EntrySource.email,
  foreign: Foreign('SAR', sar * 100),
);

/// December with a trip in Saudi riyal, from 17 Oct to 1 Nov, and a music service paid in riyal each month.
final withTrip = december.copyWith(
  entries: [
    ...december.entries,
    _abroad('trip 1', day(2026, 10, 17), 'SAMPLE HOTEL', 1200, 'Travel'),
    _abroad('trip 2', day(2026, 10, 21), 'SAMPLE MARKET', 90, 'Shopping'),
    _abroad('trip 3', day(2026, 10, 30), 'SAMPLE TAXI', 45, 'Transport'),
    _abroad('trip 4', day(2026, 11, 1), 'SAMPLE CAFE', 30),
    _abroad('music 1', day(2026, 10, 25), 'SAMPLE MUSIC', 20),
    _abroad('music 2', day(2026, 11, 25), 'SAMPLE MUSIC', 20),
  ],
);

/// December with fees to 3 universities in dollars, all for learning, so no trip, and one already labelled.
final withFees = december.copyWith(
  settings: december.settings.copyWith(ownLabels: ['Sample applications']),
  entries: [
    ...december.entries,
    _fee('fee 1', day(2026, 12, 2), 'SAMPLE UNIV', 75),
    _fee('fee 2', day(2026, 12, 4), 'SAMPLE GRAD APP', 120),
    _fee('fee 3', day(2026, 12, 9), 'SAMPLE ADMISSIONS', 90),
    _fee('fee 4', day(2026, 9, 14), 'SAMPLE COLLEGE', 60, labels: ['Sample applications']),
    Entry(
      id: 'fee back',
      kind: EntryKind.income,
      day: day(2026, 9, 20),
      name: 'SAMPLE COLLEGE',
      category: 'Income',
      amount: taka(1000),
      account: 'BRAC card',
      source: EntrySource.email,
      labels: const ['Sample applications'],
    ),
  ],
);

Entry _fee(String id, DateTime day, String name, int usd, {List<String> labels = const []}) => Entry(
  id: id,
  kind: EntryKind.spent,
  day: day,
  name: name,
  category: 'Learning',
  amount: taka(usd * 123),
  account: 'BRAC card',
  source: EntrySource.email,
  foreign: Foreign('USD', usd * 100),
  labels: labels,
);

/// December with a bank that emailed every 2 days until 16 Dec, and has been quiet for 9 days since.
final withQuiet = december.copyWith(
  accounts: [
    ...december.accounts,
    const Account(name: 'Sample Bank', kind: AccountKind.bank, amount: null),
  ],
  entries: [
    ...december.entries,
    for (var d = day(2026, 11, 2); !d.isAfter(day(2026, 12, 16)); d = d.plusDays(2))
      Entry(
        id: 'quiet ${d.toIso8601String()}',
        kind: EntryKind.spent,
        day: d,
        name: 'SAMPLE SHOP',
        category: 'Food',
        amount: taka(100),
        account: 'Sample Bank',
        source: EntrySource.email,
      ),
  ],
);

/// Long names, huge amounts, a problem and a missing amount, all at once.
final crowded = MyMoney(
  today: day(2027, 1, 31),
  investments: [Investment(name: 'A fund with a very long name', kind: InvestmentKind.other, putIn: taka(98765432))],
  questions: [
    for (var i = 0; i < 120; i++)
      Question(
        id: '$i',
        title: 'What is a shop with a very long name number $i?',
        amount: '−৳98,76,543',
        when: '31 Dec',
        account: 'Shahjalal Islami Bank',
        waiting: taka(9876543),
        seen: const [Seen(AppIcon.mail, 'Email from Shahjalal Islami Bank', 'A long line of words', '৳98,76,543')],
        answers: const [
          Answer('Yes, it was a transfer', done: 'Moved'),
          Answer('No, I paid for something', needs: Needs.category),
        ],
      ),
  ],
  sources: const [Source(kind: SourceKind.gmail, state: SourceState.stopped, latest: '', since: '23 December')],
  accounts: [
    Account(name: 'Shahjalal Islami Bank', kind: AccountKind.bank, amount: taka(123456789)),
    const Account(name: 'Rocket', kind: AccountKind.mobileWallet, amount: null),
    Account(name: 'bKash', kind: AccountKind.mobileWallet, amount: taka(50)),
    Account(name: 'Cash', kind: AccountKind.cash, amount: taka(1)),
  ],
  bills: [
    MonthlyBill(
      name: 'Apartment service charge and parking',
      amount: taka(987654321),
      date: 1,
      doneUntil: day(2027, 1, 31),
    ),
  ],
  expected: [
    Expected(name: 'Salary', amount: taka(95000), when: When(day(2027, 2, 5)), everyMonth: true, into: 'bKash'),
  ],
  entries: [
    for (var i = 1; i <= 31; i++)
      Entry(
        id: '$i',
        kind: i % 9 == 0 ? EntryKind.income : EntryKind.spent,
        day: day(2027, 1, i),
        name: 'A shop with a very long name number $i',
        category: ['খাবার ও বাজার', 'Household', 'Gas and service charge', 'Learning', 'Fun'][i % 5],
        account: 'bKash',
        amount: taka(i == 20 ? 45000000 : i * 1234),
      ),
  ],
);

/// Phones, and narrow windows. A test fails by itself when anything is drawn outside its box.
/// `wide_screens_test.dart` does the same for tablets and computers, which have another layout.
const windows = [
  (Size(320, 568), 1.0),
  (Size(320, 568), 2.0),
  (Size(390, 844), 1.35),
  (Size(430, 932), 3.1),
  (Size(730, 900), 1.0),
];

/// Opens "A way back in" over the app, as sync's setup and Settings do in a build with `ON_DEVICE`.
Future<void> openWayBack(WidgetTester tester, {Future<void> Function(LockedKey locked)? onLocked}) async {
  final page = WayBackPage(
    dataKey: List.filled(32, 0),
    hasPasskey: true,
    onBack: () {},
    onLocked: onLocked ?? (_) async {},
    memory: 8,
  );
  openFullPage(tester.element(find.byType(Navigator).first), page);
  await tester.pumpAndSettle();
}

/// Opens "Choose a password" for a new backup file, over the app.
Future<void> openSaveBackupPage(WidgetTester tester) async {
  openFullPage(
    tester.element(find.byType(Navigator).first),
    Builder(builder: (page) => SaveBackupPage(onClose: () => Navigator.of(page).pop(), memory: 8)),
  );
  await tester.pumpAndSettle();
}

/// Opens "Backup file", as Privacy and security does in a build with `ON_DEVICE`.
Future<void> openBackupPage(WidgetTester tester) async {
  openPage(tester.element(find.byType(Navigator).last), const BackupPage());
  await tester.pumpAndSettle();
}

const backupPassword = 'river tea 42';

/// Makes the file picker give a file with this [text], or none.
void useFile(String? text) {
  pickFile = () async => text;
  addTearDown(() => pickFile = pickWithDevice);
}

/// Makes the file picker give a backup of December, locked with [backupPassword].
Future<void> useBackupFile(WidgetTester tester) async {
  final backup = Backup.of(december, const {});
  useFile(await tester.runAsync(() => lockBackup(backup, backupPassword, memory: 8)));
}

/// Types it on the page that asks for the file's password, and opens the file.
Future<void> typeBackupPassword(WidgetTester tester, String password) async {
  await tester.enterText(find.byType(EditableText), password);
  await tap(tester, 'Open the file');
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
  await tester.pumpAndSettle();
}

/// Opens the code page that deleting the account asks for, over the app.
Future<void> openDeleteCode(WidgetTester tester) async {
  final page = TypeCodePage(email: 'sam@example.com', onBack: () {}, deletes: (code) async {});
  openFullPage(tester.element(find.byType(Navigator).first), page);
  await tester.pumpAndSettle();
}

/// Opens the page a new device of someone who syncs shows, over the app.
Future<void> openNewDevice(WidgetTester tester) async {
  openFullPage(tester.element(find.byType(Navigator).first), NewDevicePage(onBack: () {}, onAdded: () {}, rounds: 10));
  await tester.pumpAndSettle();
}

/// Opens "Add a device" over the app, as Privacy and security does in a build with `ON_DEVICE`.
Future<void> openAddDevice(WidgetTester tester) async {
  openFullPage(tester.element(find.byType(Navigator).first), AddDevicePage(onBack: () {}));
  await tester.pumpAndSettle();
}

/// Opens the iPhone's SMS setup over the app, as Settings does.
Future<void> openSmsSetup(WidgetTester tester, {bool gmailWorks = true}) async {
  final page = SmsSetup(
    canPassSms: true,
    gmailWorks: gmailWorks,
    onConnectGmail: () {},
    onBack: () {},
    onDone: (_) {},
    onLater: () {},
  );
  openFullPage(tester.element(find.byType(Navigator).first), page);
  await tester.pumpAndSettle();
}

/// Opens "Unlock your iPhone once" over the app.
Future<void> openUnlockOnce(WidgetTester tester, {VoidCallback? onTryAgain}) async {
  openFullPage(tester.element(find.byType(Navigator).first), UnlockOncePage(onTryAgain: onTryAgain ?? () {}));
  await tester.pumpAndSettle();
}

/// Opens "Moving your money here" over the app, at [step]. Change [step] to move it on.
Future<void> openMoveHere(WidgetTester tester, ValueNotifier<MoveStep> step) async {
  void nothing() {}
  openFullPage(
    tester.element(find.byType(Navigator).first),
    MoveHerePage(
      step: step,
      onUnlock: nothing,
      onStart: nothing,
      onTryAgain: nothing,
      onStop: nothing,
      onOpen: nothing,
    ),
  );
  await tester.pumpAndSettle();
}

/// Every step of the move, with invented numbers.
const moveSteps = <MoveStep>[
  UnlockToMove(),
  ReadyToMove(),
  Moving(MovePart.downloading, share: 0.4),
  Moving(MovePart.locking, share: 0.8),
  Moving(MovePart.checking, share: 0.95),
  Moving(MovePart.checking, share: 0.95, isPaused: true),
  MoveStopped(0.62),
  Moved(entries: 347, accounts: 9),
];

/// Writes down what Sumbeam hands to the phone, instead of handing it over.
class FakePhone implements PhoneReminders {
  final plans = <List<Reminder>>[];
  final shown = <String>[];
  var asked = 0;

  @override
  Future<bool> ask() async {
    asked++;
    return true;
  }

  @override
  Future<void> plan(List<Reminder> reminders) async => plans.add(reminders);

  @override
  Future<void> showNow(String title, String text) async => shown.add(text);
}

/// Face ID that answers as told, in turn, and then no.
class FakeFace implements FaceUnlock {
  FakeFace([this.answers = const [], this.kind = 'Face ID']);

  final List<FaceAnswer> answers;
  final String? kind;
  var asked = 0;

  @override
  Future<String?> name() async => kind;

  @override
  Future<FaceAnswer> ask(String reason) async => asked < answers.length ? answers[asked++] : FaceAnswer.no;

  /// What the Keychain holds: true after [remember], false once a face or finger was added or removed.
  var remembered = false;

  @override
  Future<bool> remember() async => remembered = true;

  @override
  Future<bool> sameFaces() async => remembered;
}

/// A lock with a passcode and Face ID on, closed. [answers] are what Face ID says after it was turned on.
Future<Lock> lockedWithFace([List<FaceAnswer> answers = const []]) async {
  final lock = Lock(KeptWhileOpen(), rounds: 1, face: FakeFace([FaceAnswer.yes, ...answers]));
  // Short waits only, since widget tests keep their own clock.
  for (var i = 0; i < 5; i++) {
    await Future<void>.value();
  }
  await lock.choose('274910');
  await lock.turnFaceOn();
  lock.close();
  return lock;
}

/// An old card the person closed, which owes nothing. It is on the "Closed cards" page.
final withClosedCard = december.copyWith(
  accounts: [
    ...december.accounts,
    Account(name: 'Old card', kind: AccountKind.card, amount: 0, closedOn: day(2026, 3, 2)),
  ],
);

/// A plain photo, as the picker would give it.
Future<Uint8List> inventedPhoto(Size size) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(Offset.zero & size, ui.Paint()..color = const Color(0xff336699));
  final image = await recorder.endRecording().toImage(size.width.toInt(), size.height.toInt());
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  return png!.buffer.asUint8List();
}

/// The BRAC card's bank says ৳5,000 less is left than the app counts, in two alerts days apart (CC24).
/// December with "Are these one shop?" first in the Inbox (C31).
final withSameShop = december.copyWith(
  questions: [
    ...readMoney(
      Tables({
        'questions': [
          {
            'id': 'same-shop',
            'key': 'same_shop:SAMPLE CAFE BANANI|SAMPLE CAFE GULSHAN',
            'type': 'same_shop',
            'detail': {
              'keep': 'SAMPLE CAFE',
              'names': [
                {'name': 'SAMPLE CAFE GULSHAN', 'payments': 6, 'last': '2026-12-02T08:00:00Z'},
                {'name': 'SAMPLE CAFE BANANI', 'payments': 2, 'last': '2026-11-28T08:00:00Z'},
              ],
            },
          },
        ],
      }),
      today: day(2026, 12, 29),
    ).questions,
    ...december.questions,
  ],
);

final withLimitGap = () {
  final card = december.accountCalled('BRAC card')!;
  final limit = CardLimit(
    kind: LimitKind.one,
    isChosen: true,
    taka: card.limit.taka,
    takaLeft: card.limit.taka! - card.amount! - 500000,
    steadySince: DateTime.utc(2026, 12, 20),
  );
  final money = december.withLimit(card.name, limit);
  final question = limitGapQuestion(
    money.accountCalled(card.name)!,
    entries: money.entries,
    accounts: money.accounts,
    iconOf: (_) => AppIcon.card,
  )!;
  return money.copyWith(questions: [...money.questions, question]);
}();

/// Stands in for the camera on the scan page, which can't run in tests. [seen] and [problem] act as the camera would.
class FakeCamera {
  late ValueChanged<String> seen;
  late ValueChanged<CameraProblem?> problem;

  Widget call(ValueChanged<String> onSeen, ValueChanged<CameraProblem?> onProblem) {
    seen = onSeen;
    problem = onProblem;
    return const EmptyCamera();
  }
}

/// Opens the scan page with [camera].
Future<void> openScanPage(WidgetTester tester, FakeCamera camera) async {
  openFullPage(
    tester.element(find.byType(Navigator).first),
    ScanPage(onBack: () {}, onRead: (_) {}, camera: camera.call),
  );
  await tester.pumpAndSettle();
}

/// Every state of the scan page, as the camera brings them.
const scanStates = [null, CameraProblem.busy, CameraProblem.refused, CameraProblem.none, null];
