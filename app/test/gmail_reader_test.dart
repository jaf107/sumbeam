// Fetching Gmail on the device, against a fake Gmail. Every sender, shop, number and amount here is invented.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sumbeam/local/gmail_reader.dart';
import 'package:sumbeam_reader/sumbeam_reader.dart';

typedef Mail = ({String id, String sender, DateTime at, String text});

/// Behaves like Gmail: listings are newest first, 60 to a page, and access can be refused.
class FakeGmail {
  List<Mail> mails = [];
  List<String> fetched = [];
  List<String> queries = [];

  /// How many more emails can be read this minute.
  int allowance = 1 << 30;
  bool refused = false;

  late final client = MockClient((req) async {
    if (refused) return http.Response('', 401);
    final id = RegExp(r'messages/(.+)$').firstMatch(req.url.path)?[1];
    if (id != null) {
      if (allowance <= 0) {
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'error': {
                'errors': [
                  {'reason': 'rateLimitExceeded'},
                ],
              },
            }),
          ),
          403,
        );
      }
      allowance--;
      fetched.add(id);
      final m = mails.where((m) => m.id == id).firstOrNull;
      if (m == null) return http.Response('', 404);
      // A sender of 'me' is the person's own Shortcut, which sends an SMS on as an email.
      final own = m.sender == 'me';
      return _json({
        'id': id,
        'internalDate': '${m.at.millisecondsSinceEpoch}',
        'labelIds': [own ? 'SENT' : 'INBOX'],
        'payload': {
          'mimeType': 'text/plain',
          'headers': [
            own ? {'name': 'Subject', 'value': 'Sumbeam SMS'} : {'name': 'From', 'value': '"Bank A" <${m.sender}>'},
          ],
          'body': {'data': base64Url.encode(utf8.encode(m.text))},
        },
      });
    }
    final q = req.url.queryParameters['q']!;
    queries.add(q);
    final after = int.parse(RegExp(r'after:(\d+)').firstMatch(q)![1]!) * 1000;
    final before = int.tryParse(RegExp(r'before:(\d+)').firstMatch(q)?[1] ?? '');
    final hits =
        mails
            .where((m) => m.at.millisecondsSinceEpoch > after)
            .where((m) => before == null || m.at.millisecondsSinceEpoch < before * 1000)
            .toList()
          ..sort((a, b) => b.at.compareTo(a.at));
    final start = int.parse(req.url.queryParameters['pageToken'] ?? '0');
    return _json({
      'messages': [
        for (final m in hits.skip(start).take(60)) {'id': m.id},
      ],
      if (hits.length > start + 60) 'nextPageToken': '${start + 60}',
    });
  });

  static http.Response _json(Object body) => http.Response.bytes(utf8.encode(jsonEncode(body)), 200);
}

final now = DateTime.now().toUtc();
DateTime daysAgo(num days) => now.subtract(Duration(minutes: (days * 24 * 60).round()));

var _count = 0;
Mail mail(String sender, DateTime at, String text) => (id: 'm${++_count}', sender: sender, at: at, text: text);

Mail purchase(DateTime at, String shop, String amount) => mail(
  'noreply@bank-a.example',
  at,
  'Dear Cardholder:\n\nA transaction was made using your card, details stated below:\n\n'
      '| *Merchant Name* | $shop |\n| *Transacted Amount* | $amount |\n| *Transacted Currency* | BDT |\n'
      '| *Transaction Date and Time* | ${at.toIso8601String().substring(0, 10)} BST |\n'
      '| *Card Number (Only last 4 digits)* | ***3333 |',
);

void main() {
  late FakeGmail gmail;
  late GmailReader reader;

  setUp(() {
    gmail = FakeGmail();
    reader = GmailReader(() async => 'access', gmail.client);
  });

  test('keeps payments only, once, with who sent them and when', () async {
    gmail.mails = [
      purchase(daysAgo(3), 'SAMPLE SHOP', '1,200.00'),
      mail(
        'bank@bank-a.example',
        daysAgo(1),
        'Your OTP is 123456 for a transaction of BDT 900.00 on card ***3333. Do not share it.',
      ),
      mail('shop@shop.example', daysAgo(1), 'Thanks for your order! Total paid: Tk 450. Your payment was received.'),
    ];
    final run = await reader.fetch(start: daysAgo(90), now: now);
    expect(run.read, 3);
    expect(run.more, isFalse);
    final email = run.emails.single;
    expect(email.id, gmail.mails[0].id);
    expect(email.sender, 'noreply@bank-a.example');
    expect(email.senderName, 'Bank A');
    expect(email.receivedAt, gmail.mails[0].at.copyWith(microsecond: 0));
    expect(email.text, contains('SAMPLE SHOP'));
    expect(email.result, isA<Understood>());

    gmail.fetched.clear();
    final again = await reader.fetch(
      start: daysAgo(90),
      syncedTo: run.syncedTo,
      coveredFrom: run.coveredFrom,
      seen: {email.id},
      now: now,
    );
    expect(again.emails, isEmpty);
    expect(gmail.fetched, isNot(contains(email.id)));
  });

  test('reads from the start day, and further back when the person moves it', () async {
    final recent = purchase(daysAgo(5), 'SAMPLE SHOP', '100.00');
    final older = purchase(daysAgo(20), 'SAMPLE CAFE', '200.00');
    gmail.mails = [recent, older];
    final first = await reader.fetch(start: daysAgo(10), now: now);
    expect(first.emails.map((e) => e.id), [recent.id]);
    expect(gmail.queries.single, contains('after:${daysAgo(10).millisecondsSinceEpoch ~/ 1000}'));

    final back = await reader.fetch(
      start: daysAgo(30),
      syncedTo: first.syncedTo,
      coveredFrom: first.coveredFrom,
      seen: {recent.id},
      now: now,
    );
    expect(back.emails.map((e) => e.id), [older.id]);
    expect(back.coveredFrom, daysAgo(30));
    expect(back.more, isFalse);
  });

  test('a long first import runs in parts of 100, oldest first, over many pages, and misses nothing', () async {
    gmail.mails = [for (var i = 0; i < 230; i++) purchase(daysAgo(80 - i / 4), 'SHOP $i', '${100 + i}.00')];
    final seen = <String>{};
    final runs = <int>[];
    DateTime? syncedTo, coveredFrom;
    for (var more = true; more;) {
      final run = await reader.fetch(
        start: daysAgo(90),
        syncedTo: syncedTo,
        coveredFrom: coveredFrom,
        seen: seen,
        now: now,
      );
      runs.add(run.emails.length);
      seen.addAll(run.emails.map((e) => e.id));
      (syncedTo, coveredFrom, more) = (run.syncedTo, run.coveredFrom, run.more);
    }
    expect(runs, [100, 100, 30]);
    expect(seen, hasLength(230));
    expect(gmail.fetched.toSet(), hasLength(gmail.fetched.length));
  });

  test('when Google wants a pause, what was read comes back and the next run goes on from there', () async {
    gmail.mails = [for (var i = 0; i < 60; i++) purchase(daysAgo(80 - i), 'SHOP $i', '${100 + i}.00')];
    gmail.allowance = 40;
    final first = await reader.fetch(start: daysAgo(90), now: now);
    expect((first.emails.length, first.read, first.limited, first.more), (40, 40, true, true));

    final seen = first.emails.map((e) => e.id).toSet();
    final paused = await reader.fetch(
      start: daysAgo(90),
      syncedTo: first.syncedTo,
      coveredFrom: first.coveredFrom,
      seen: seen,
      now: now,
    );
    expect((paused.emails.length, paused.limited, paused.more), (0, true, true));

    gmail.allowance = 1 << 30;
    final rest = await reader.fetch(
      start: daysAgo(90),
      syncedTo: paused.syncedTo,
      coveredFrom: paused.coveredFrom,
      seen: seen,
      now: now,
    );
    expect((rest.emails.length, rest.limited, rest.more), (20, false, false));
    expect(gmail.fetched.toSet(), hasLength(gmail.fetched.length));
  });

  test('an SMS the Shortcut sent on as an email arrives as an SMS, at the time it came', () async {
    final came = daysAgo(1).copyWith(microsecond: 0, millisecond: 0);
    gmail.mails = [
      mail(
        'me',
        came.add(const Duration(minutes: 30)),
        'From: SampleWallet\nAt: ${came.toIso8601String()}\n'
            'Message: You have received Tk 500.00 from 01*******99. Balance Tk 1,200.00. TrxID ABC123XYZ9',
      ),
    ];
    final sms = (await reader.fetch(start: daysAgo(90), now: now)).emails.single;
    expect((sms.channel, sms.sender, sms.senderName, sms.receivedAt), ('sms', 'SampleWallet', '', came));
    expect(sms.text, isNot(contains('From:')));
  });

  test('a refused token means the person connects again', () async {
    gmail.refused = true;
    await expectLater(reader.fetch(start: daysAgo(90)), throwsA(isA<GmailReconnect>()));
  });

  test('searches with the same words as the server', () {
    final server = File('../server/google.ts').readAsStringSync();
    String words(String name) => RegExp("const $name = '([^']+)'").firstMatch(server)![1]!;
    final expected =
        '({${words('MONEY_WORDS')}} {${words('PAYMENT_WORDS')}} -in:sent -in:drafts -in:chats -category:promotions) '
        'OR (in:sent subject:"Sumbeam SMS")';
    expect(
      server,
      contains(
        '`({\${MONEY_WORDS}} {\${PAYMENT_WORDS}} -in:sent -in:drafts -in:chats -category:promotions) '
        'OR (in:sent subject:"Sumbeam SMS")`',
      ),
    );
    expect(moneyMail, expected);
  });
}
