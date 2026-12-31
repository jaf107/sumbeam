import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sumbeam/lock/kept_on_phone.dart';
import 'package:sumbeam/made_up/december.dart';
import 'package:sumbeam/money/days.dart';
import 'package:sumbeam/money/expected.dart';
import 'package:sumbeam/money/money_store.dart';
import 'package:sumbeam/money/my_money.dart';
import 'package:sumbeam/money/question.dart';
import 'package:sumbeam/money/quiet.dart';
import 'package:sumbeam/notify/keep_reminders.dart';
import 'package:sumbeam/notify/reminder_list.dart';
import 'package:sumbeam/saving/save_settings.dart';
import 'package:sumbeam/settings/settings.dart';

import 'support.dart';

/// The invented December, with only the questions and switches a test gives. Christmas, at noon.
MyMoney _money({List<Question> questions = const [], Set<NoticeAbout>? notices}) => december.copyWith(
  questions: questions,
  settings: notices == null ? december.settings : december.settings.copyWith(notices: notices),
);

final _noon = DateTime(2026, 12, 25, 12);

Question _ask(String id, {String? settles}) => Question(
  id: id,
  title: 'Did you get it?',
  detail: '',
  seen: const [],
  answers: [
    Answer('Yes', settles: settles),
    const Answer('No'),
  ],
);

void main() {
  group('what gets planned', () {
    test('bills the morning before, and expected money the morning after its day', () {
      final all = remindersFor(_money(), _noon);
      expect(
        all,
        contains((
          at: DateTime(2026, 12, 31, 9),
          title: 'House rent',
          text: 'House rent is due tomorrow.',
          everyDay: false,
        )),
      );
      expect(
        all,
        contains((at: DateTime(2027, 1, 2, 9), title: 'Internet', text: 'Internet is due tomorrow.', everyDay: false)),
      );
      expect(
        all,
        contains((at: DateTime(2027, 1, 6, 9), title: 'Salary', text: 'Salary hasn’t come yet.', everyDay: false)),
      );
      expect(all.every((r) => !r.text.contains('৳')), isTrue, reason: 'no amount on the lock screen');
      expect([...all.map((r) => r.at)], orderedEquals([...all.map((r) => r.at)]..sort()));
    });

    test('a card bill 5 days and 1 day before, and none once it is fully paid (CC6)', () {
      List<Reminder> card(MyMoney money) =>
          remindersFor(money, _noon).where((r) => r.title == 'BRAC card bill').toList();
      expect(card(_money()), [
        (
          at: DateTime(2026, 12, 31, 9),
          title: 'BRAC card bill',
          text: 'BRAC card bill is due in 5 days.',
          everyDay: false,
        ),
        (
          at: DateTime(2027, 1, 4, 9),
          title: 'BRAC card bill',
          text: 'BRAC card bill is due tomorrow.',
          everyDay: false,
        ),
      ]);
      final paid = _money().copyWith(
        accounts: [for (final a in december.accounts) a.name == 'BRAC card' ? a.copyWith(amount: 0) : a],
      );
      expect(card(paid), isEmpty);
      expect(card(_money(notices: {NoticeAbout.otherBill})), isEmpty, reason: 'the card bill switch is off');
      expect(
        remindersFor(_money(), DateTime(2027, 1, 1)).where((r) => r.text.contains('BRAC card bill is due in')),
        isEmpty,
      );
    });

    test('the Inbox once a day at the chosen time, with the count, and only when something waits', () {
      final two = _money(questions: [_ask('a'), _ask('b')]);
      expect(remindersFor(two, _noon).first, (
        at: DateTime(2026, 12, 25, 21),
        title: 'Inbox',
        text: '2 questions wait in your Inbox.',
        everyDay: true,
      ));
      expect(remindersFor(two, DateTime(2026, 12, 25, 22)).first.at, DateTime(2026, 12, 26, 21));
      expect(remindersFor(_money(), _noon).where((r) => r.title == 'Inbox'), isEmpty);
    });

    test('nothing for a switch that is off, or for a day that is over', () {
      expect(remindersFor(_money(questions: [_ask('a')], notices: const {}), _noon), isEmpty);
      expect(remindersFor(_money(), DateTime(2027, 1, 7)).where((r) => r.title == 'Salary'), isEmpty);
    });

    test('money is not called late while its question waits (E16)', () {
      final asked = _money(questions: [_ask('s', settles: Expected.salary)]);
      expect(remindersFor(asked, _noon).where((r) => r.title == Expected.salary), isEmpty);
    });

    test('reads the times the page offers', () {
      expect(clockTime('9:00 pm'), (21, 0));
      expect(clockTime('12:30 am'), (0, 30));
      expect(clockTime('12:00 pm'), (12, 0));
      final after = december.copyWith(settings: december.settings.copyWith(asksAt: '10:00 pm'));
      expect(saveSettings(december, after, '').first.row['summary_time'], '22:00:00');
    });
  });

  group('keeping them up to date', () {
    test('plans again when an answer changes, takes back what no longer applies, and skips what didn’t change', () {
      final store = MoneyStore(_money(questions: [_ask('s', settles: Expected.salary)]));
      final phone = FakePhone();
      KeepReminders(store, phone, KeptWhileOpen(), clock: () => _noon);
      expect(phone.plans.single.where((r) => r.title == 'Salary'), isEmpty);
      store.change(_money());
      expect(phone.plans.last.where((r) => r.title == 'Salary'), hasLength(1), reason: 'the question is answered');
      store.change(_money(notices: {NoticeAbout.questions}));
      expect(phone.plans.last, isEmpty, reason: 'bills and late money are off');
      final count = phone.plans.length;
      store.change(_money(notices: {NoticeAbout.questions}));
      expect(phone.plans, hasLength(count));
    });

    test('a quiet bank is told once per quiet spell, and only with its switch on', () {
      MyMoney quiet({bool isOn = true}) =>
          withQuiet.copyWith(settings: withQuiet.settings.copyWith(notices: isOn ? {NoticeAbout.bankQuiet} : const {}));
      final kept = KeptWhileOpen();
      final store = MoneyStore(quiet(isOn: false));
      final phone = FakePhone();
      KeepReminders(store, phone, kept, clock: () => _noon);
      expect(phone.shown, isEmpty, reason: 'the switch is off');

      store.change(quiet());
      expect(phone.shown, ['No messages from Sample Bank for 9 days?']);
      store.change(quiet().copyWith(questions: [_ask('other')]));
      expect(phone.shown, hasLength(1), reason: 'the same spell, after another change');

      KeepReminders(MoneyStore(quiet()), phone, kept, clock: () => _noon);
      expect(phone.shown, hasLength(1), reason: 'a restart doesn’t tell again');

      // One more message on 17 December, and still nothing for 8 days since: a new quiet spell.
      final wroteAgain = quiet().copyWith(
        entries: [
          ...withQuiet.entries,
          withQuiet.entries.last.copyWith(id: 'again', day: day(2026, 12, 17)),
        ],
      );
      store.change(wroteAgain);
      expect(phone.shown, hasLength(2), reason: 'a new quiet spell after a new message');
      expect(phone.shown.last, startsWith('No messages from Sample Bank for 8 days'));
    });

    test('a quiet spell the person answered is never told', () {
      final spell = withQuiet.quietSources(withQuiet.today).single;
      final answered = withQuiet.withQuietAnswered(spell, forGood: false);
      final phone = FakePhone();
      KeepReminders(
        MoneyStore(answered.copyWith(settings: answered.settings.copyWith(notices: {NoticeAbout.bankQuiet}))),
        phone,
        KeptWhileOpen(),
        clock: () => _noon,
      );
      expect(phone.shown, isEmpty);
    });
  });

  group('a bank planned ahead', () {
    /// Sample Bank emailed every 2 days, the last time on [last]. Only Sample Bank, with the quiet switch [isOn].
    MyMoney bank(DateTime last, {DateTime? today, bool isOn = true}) {
      final entries = [
        for (final e in withQuiet.entries)
          if (e.account == 'Sample Bank') e,
        withQuiet.entries.last.copyWith(id: 'last', day: last),
      ];
      return MyMoney(
        today: today ?? withQuiet.today,
        accounts: withQuiet.accounts.where((a) => a.name == 'Sample Bank').toList(),
        entries: entries,
        sources: withQuiet.sources,
        settings: withQuiet.settings.copyWith(notices: isOn ? {NoticeAbout.bankQuiet} : const {}),
      );
    }

    test('one reminder at 9:00 am on the day it would go quiet, asked as a question', () {
      expect(remindersFor(bank(day(2026, 12, 24)), _noon), [
        (
          at: DateTime(2026, 12, 31, 9),
          title: 'Sample Bank',
          text: 'No messages from Sample Bank for 7 days?',
          everyDay: false,
        ),
      ]);
      expect(remindersFor(bank(day(2026, 12, 24), isOn: false), _noon), isEmpty);
    });

    test('a newer message moves it, and the old one is taken back', () {
      final store = MoneyStore(bank(day(2026, 12, 22)));
      final phone = FakePhone();
      KeepReminders(store, phone, KeptWhileOpen(), clock: () => _noon);
      expect(phone.plans.last.single.at, DateTime(2026, 12, 29, 9));
      store.change(bank(day(2026, 12, 24)));
      expect(phone.plans.last.single.at, DateTime(2026, 12, 31, 9));
    });

    test('opening Sumbeam on that day doesn’t tell it again, but a spell nobody planned is told', () {
      final kept = KeptWhileOpen();
      final phone = FakePhone();
      KeepReminders(MoneyStore(bank(day(2026, 12, 24))), phone, kept, clock: () => _noon);
      KeepReminders(MoneyStore(bank(day(2026, 12, 24), today: day(2026, 12, 31))), phone, kept);
      expect(phone.shown, isEmpty, reason: 'the planned one came at 9:00 am');

      KeepReminders(MoneyStore(bank(day(2026, 12, 24), today: day(2026, 12, 31))), phone, KeptWhileOpen());
      expect(phone.shown, ['No messages from Sample Bank for 7 days?'], reason: 'a phone that planned nothing');
    });

    test('a spell the person answered is never planned', () {
      final quiet = bank(day(2026, 12, 24));
      final spell = quiet.comingQuiet(quiet.today).single;
      expect(remindersFor(quiet.withQuietAnswered(spell, forGood: false), _noon), isEmpty);
      expect(remindersFor(quiet.withQuietAnswered(spell, forGood: true), _noon), isEmpty);
    });
  });

  group('the sheet', () {
    test('is asked once on each phone, whatever the answer', () async {
      final kept = KeptWhileOpen();
      final phone = FakePhone();
      final reminders = KeepReminders(MoneyStore(_money()), phone, kept, clock: () => _noon);
      expect(reminders.shouldAsk, isTrue);
      await reminders.answered(allow: false);
      expect((reminders.shouldAsk, phone.asked), (false, 0));
      expect(KeepReminders(MoneyStore(_money()), phone, kept).shouldAsk, isFalse);
    });

    testWidgets('the system asks only after Allow', (tester) async {
      final phone = FakePhone();
      await openApp(tester, reminders: phone);
      expect(find.text('Allow reminders?'), findsOneWidget);
      await tap(tester, 'Not now');
      expect(phone.asked, 0);
      expect(find.text('Allow reminders?'), findsNothing);

      // A new phone, so a new start.
      await tester.pumpWidget(const SizedBox());
      await openApp(tester, reminders: phone);
      await tap(tester, 'Allow');
      expect(phone.asked, 1);
    });

    testWidgets('isn’t there without the phone app', (tester) async {
      await openApp(tester);
      expect(find.text('Allow reminders?'), findsNothing);
    });
  });
}
