import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/inbox/inbox_screen.dart';
import 'package:sumbeam/backup/last_backup.dart';
import 'package:sumbeam/inbox/todo_card.dart';
import 'package:sumbeam/lock/lock.dart';
import 'package:sumbeam/made_up/december.dart';
import 'package:sumbeam/made_up/made_up_server.dart';
import 'package:sumbeam/money/days.dart';
import 'package:sumbeam/server/server.dart';
import 'package:sumbeam/shared/detail_page.dart';
import 'package:sumbeam/shared/open_page.dart';
import 'package:sumbeam/shared/switch_row.dart';
import 'package:sumbeam/sync/sync_row.dart';

import '../support.dart';

/// Turning sync off (P11) and the backup file (P12), as drawn in docs/drawings/sync-off-and-backup.html.
void main() {
  setUpAll(loadFonts);

  Lock lockOf(WidgetTester tester) => LockScope.of(tester.element(find.byType(Navigator).last));

  group('turning sync off', () {
    Future<void> openSync(WidgetTester tester, Server server) async {
      await server.syncAcrossDevices(on: true);
      await openApp(tester, server: server);
      openPage(tester.element(find.byType(Navigator).last), const DetailPage(title: 'Test', children: [SyncRow()]));
      await tester.pumpAndSettle();
      await tap(tester, RegExp('^Sync across devices'));
      expect(find.text('Turn off sync?'), findsOneWidget);
    }

    bool isOn(WidgetTester tester) => tester.widget<SwitchRow>(find.byType(SwitchRow)).isOn;

    testWidgets('Keep syncing and Cancel change nothing', (tester) async {
      final server = _Server();
      await openSync(tester, server);
      await tap(tester, 'Keep syncing');
      expect(isOn(tester), isTrue);
      await tap(tester, RegExp('^Sync across devices'));
      await tap(tester, RegExp('^Stop on all devices'));
      await tap(tester, 'Cancel');
      expect((isOn(tester), server.deleted), (true, 0));
    });

    testWidgets('on this phone only, the locked copy stays', (tester) async {
      final server = _Server();
      await openSync(tester, server);
      await tap(tester, RegExp('^Stop on this phone only'));
      expect((isOn(tester), server.deleted, await server.isSyncing()), (false, 0, false));
    });

    testWidgets('on all devices, it asks once more and deletes the locked copy', (tester) async {
      final server = _Server();
      await openSync(tester, server);
      await tap(tester, RegExp('^Stop on all devices'));
      expect(find.text('Delete the locked copy?'), findsOneWidget);
      expect(server.deleted, 0);
      await tap(tester, 'Delete it');
      expect((isOn(tester), server.deleted), (false, 1));
      expect(find.text('Sync is off. The locked copy is deleted.', findRichText: true), findsOneWidget);
    });

    testWidgets('without internet, sync stays on and says so', (tester) async {
      final server = _Server()..problem = ServerProblem.noInternet;
      await openSync(tester, server);
      await tap(tester, RegExp('^Stop on all devices'));
      await tap(tester, 'Delete it');
      expect(isOn(tester), isTrue);
      expect(find.textContaining('Sync is still on. Connect to the internet', findRichText: true), findsOneWidget);
    });

    testWidgets('a backup file can be saved first', (tester) async {
      await openSync(tester, _Server());
      await tap(tester, RegExp('^Stop on all devices'));
      await tap(tester, 'Save a backup file first');
      expect(find.text('Choose a password'), findsOneWidget);
    });
  });

  group('saving', () {
    final saved = <Map<Object?, Object?>>[];
    Object? answer;

    setUp(() {
      saved.clear();
      answer = true;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('app.sumbeam/save-file'),
        (call) async {
          saved.add(call.arguments as Map<Object?, Object?>);
          return answer;
        },
      );
    });

    Future<void> type(WidgetTester tester, String password, String again) async {
      await tester.enterText(find.byType(EditableText).at(0), password);
      await tester.enterText(find.byType(EditableText).at(1), again);
      await tap(tester, 'Save the file');
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pumpAndSettle();
    }

    testWidgets('a short password and two that differ save nothing', (tester) async {
      await openApp(tester);
      await openSaveBackupPage(tester);
      await type(tester, 'tea', 'tea');
      expect(find.text('Use at least 8 letters or digits'), findsOneWidget);
      await type(tester, 'river tea 42', 'river tea 43');
      expect(find.text('The two don’t match'), findsOneWidget);
      expect(saved, isEmpty);
    });

    testWidgets('the phone’s save page gets a locked file, and the day is remembered', (tester) async {
      await openApp(tester);
      await openSaveBackupPage(tester);
      await type(tester, 'river tea 42', 'river tea 42');
      expect(saved.single['name'], 'Sumbeam backup 25 December 2026.json');
      expect(saved.single['text'], isNot(contains('Shwapno')));
      expect(lastBackup(lockOf(tester).kept), december.today);
      expect(find.text('Backup saved', findRichText: true), findsOneWidget);
      expect(find.text('Choose a password'), findsNothing);
    });

    testWidgets('closing the phone’s save page keeps what was typed, and no day', (tester) async {
      answer = false;
      await openApp(tester);
      await openSaveBackupPage(tester);
      await type(tester, 'river tea 42', 'river tea 42');
      expect(find.text('Choose a password'), findsOneWidget);
      expect(button('Save the file'), findsOneWidget);
      expect(lastBackup(lockOf(tester).kept), isNull);
    });
  });

  group('opening', () {
    testWidgets('on a new phone: the file, its password, what is in it, and everything is back', (tester) async {
      await useBackupFile(tester);
      final server = MadeUpServer(speed: Duration.zero);
      await openSetup(tester, server: server);
      await tap(tester, 'Open a backup file');
      expect(find.text('Type its password'), findsOneWidget);
      await typeBackupPassword(tester, 'wrong one');
      expect(find.text('That password doesn’t open this file'), findsOneWidget);
      await typeBackupPassword(tester, backupPassword);
      expect(find.text('Backup of 25 December'), findsOneWidget);
      expect(find.text('${december.entries.length} entries'), findsOneWidget);
      expect(server.isGuest, isFalse, reason: 'nothing is done before Bring it back');
      await tap(tester, 'Bring it back');
      expect(find.text('Everything is back'), findsOneWidget);
      expect(server.isGuest, isTrue);
      await tap(tester, 'Not now');
      expect(button(RegExp('^Settings')), findsOneWidget, reason: 'the tabs are open');
    });

    testWidgets('the Android app doesn’t ask for Gmail', (tester) async {
      androidApp();
      await useBackupFile(tester);
      await openSetup(tester);
      await tap(tester, 'Open a backup file');
      await typeBackupPassword(tester, backupPassword);
      await tap(tester, 'Bring it back');
      expect(button('Connect Gmail'), findsNothing);
      expect(button('Open Sumbeam'), findsOneWidget);
    });

    testWidgets('another file says it isn’t one, and no file changes nothing', (tester) async {
      await openSetup(tester);
      useFile('hello');
      await tap(tester, 'Open a backup file');
      expect(find.text('That isn’t a Sumbeam backup file', findRichText: true), findsOneWidget);
      useFile(null);
      await tap(tester, 'Open a backup file');
      expect(find.text('That isn’t a Sumbeam backup file', findRichText: true), findsNothing);
      expect(find.text('Type its password'), findsNothing);
    });

    testWidgets('a phone with entries refuses before a file is picked', (tester) async {
      await openApp(tester, server: _Server());
      await openBackupPage(tester);
      await tap(tester, RegExp('^Open a backup file'));
      expect(find.text('This phone already has entries'), findsOneWidget);
      await tap(tester, 'OK');
      expect(find.text('Backup file'), findsOneWidget);
    });
  });

  group('the Inbox', () {
    Future<void> openInboxAfter(WidgetTester tester, int days, {Server? server}) async {
      // One question, so that everything is in sight.
      await openApp(
        tester,
        server: server,
        data: december.copyWith(questions: [december.questions.first]),
      );
      markBackup(lockOf(tester).kept, december.today.plusDays(-days));
      openPage(tester.element(find.byType(Navigator).last), const InboxScreen());
      await tester.pumpAndSettle();
    }

    final card = find.byWidgetPredicate((w) => w is TodoCard && w.title == 'Save a new backup?');

    testWidgets('asks 30 days after the last backup, and Not now puts it off', (tester) async {
      await openInboxAfter(tester, 30);
      await tester.ensureVisible(card);
      expect(tester.widget<TodoCard>(card).detail, 'The last one is from 25 November');
      await tester.tap(find.descendant(of: card, matching: words('Not now')));
      await tester.pumpAndSettle();
      expect(card, findsNothing);
    });

    testWidgets('doesn’t ask earlier, or while the devices sync', (tester) async {
      await openInboxAfter(tester, 29);
      expect(card, findsNothing);
      await tester.pumpWidget(const SizedBox());
      final syncing = MadeUpServer(speed: Duration.zero);
      await syncing.syncAcrossDevices(on: true);
      await openInboxAfter(tester, 40, server: syncing);
      expect(card, findsNothing);
    });
  });
}

/// Keeps entries already, and counts how often the locked copy was deleted.
class _Server extends MadeUpServer {
  _Server() : super(speed: Duration.zero);

  ServerProblem? problem;
  var deleted = 0;

  @override
  Future<bool> keepsNothing() async => false;

  @override
  Future<void> stopSyncEverywhere() async {
    if (problem case final problem?) throw problem;
    deleted++;
    await super.stopSyncEverywhere();
  }
}
