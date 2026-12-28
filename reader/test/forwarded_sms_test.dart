import 'dart:convert';

import 'package:sumbeam_reader/sumbeam_reader.dart';
import 'package:test/test.dart';

/// An email as Gmail gives it. Every value is invented.
Map<String, Object?> mail(
  String body, {
  String subject = 'Sumbeam SMS',
  List<String> labels = const ['SENT', 'INBOX'],
}) => {
  'labelIds': labels,
  'payload': {
    'mimeType': 'text/plain',
    'headers': [
      {'name': 'Subject', 'value': subject},
    ],
    'body': {'data': base64Url.encode(utf8.encode(body))},
  },
};

void main() {
  final sentAt = DateTime.utc(2026, 12, 28, 5);
  const body =
      'From: SampleWallet\n'
      'At: 2026-12-28T10:53:00+06:00\n'
      'Message: You have received Tk 500.00 from 01*******99. Balance Tk 1,200.00. TrxID ABC123XYZ9';

  test('an SMS the Shortcut sent on keeps its sender, its time and its text', () {
    final sms = forwardedSms(mail(body), sentAt)!;
    expect(sms.sender, 'SampleWallet');
    expect(sms.receivedAt, DateTime.utc(2026, 12, 28, 4, 53));
    expect(sms.text, startsWith('You have received Tk 500.00'));
  });

  test('a text over several lines is kept whole', () {
    final sms = forwardedSms(
      mail('From: SampleBank\nAt: 2026-12-28T10:00:00+06:00\nMessage: line one\nline two'),
      sentAt,
    );
    expect(sms!.text, 'line one\nline two');
  });

  test('only an email the person sent themself counts, so nobody else can send one in', () {
    expect(forwardedSms(mail(body, labels: ['INBOX']), sentAt), isNull);
    expect(forwardedSms(mail(body, subject: 'Your statement'), sentAt), isNull);
    expect(forwardedSms(mail('From: SampleWallet\nAt: 2026-12-28T10:53:00+06:00'), sentAt), isNull);
  });

  test('a time later than the email, much older or missing becomes the time the email came', () {
    for (final at in ['2026-12-28T12:00:00+06:00', '2026-12-01T10:00:00+06:00', 'soon', '']) {
      final sms = forwardedSms(mail('From: SampleWallet\nAt: $at\nMessage: Tk 10 sent'), sentAt)!;
      expect(sms.receivedAt, sentAt, reason: at);
    }
  });

  test('an At or From line inside the SMS changes nothing, even when the Shortcut left them empty', () {
    final sms = forwardedSms(
      mail('From:\nAt:\nMessage: Tk 10 sent.\nFrom: SampleBank\nAt: 2026-12-27T10:00:00+06:00'),
      sentAt,
    )!;
    expect(sms.receivedAt, sentAt);
    expect(sms.sender, '');
    expect(sms.text, 'Tk 10 sent.\nFrom: SampleBank\nAt: 2026-12-27T10:00:00+06:00');
  });

  test('Message must be one of the first three lines', () {
    expect(
      forwardedSms(mail('Hello\nFrom: SampleBank\nAt: 2026-12-28T10:53:00+06:00\nMessage: Tk 10 sent'), sentAt),
      isNull,
    );
  });

  test('a phone number is no sender, because it may be a friend', () {
    final sms = forwardedSms(mail('From: +8801*******99\nAt: 2026-12-28T10:53:00+06:00\nMessage: Tk 10 sent'), sentAt)!;
    expect(sms.sender, '');
  });
}
