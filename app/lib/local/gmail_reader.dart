/// Fetches money emails from Gmail on the device, so the server never sees one.
/// It does what server/sync.ts and server/google.ts do, but saves nothing. The caller saves what it returns.
library;

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:sumbeam_reader/sumbeam_reader.dart';

/// Google refused the access, so the person has to connect Gmail again.
class GmailReconnect implements Exception {}

/// Gmail gave an answer we can't use. The text is ours and safe to log.
class GmailProblem implements Exception {
  GmailProblem(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Too many requests for now. Google allows each person about 100 full emails a minute.
class _Limit extends GmailProblem {
  _Limit(super.message);
}

/// One email that is worth saving.
class NewEmail {
  const NewEmail({
    required this.id,
    this.channel = 'email',
    required this.sender,
    required this.senderName,
    required this.receivedAt,
    required this.text,
    required this.result,
    this.pdf,
  });

  /// Gmail's id. The same email always has the same one.
  final String id;

  /// 'sms' for an SMS the person's Shortcut sent on as an email.
  final String channel;
  final String sender;

  /// What the sender calls itself. Empty when there is only an address.
  final String senderName;
  final DateTime receivedAt;

  /// Only the part worth keeping, with long numbers hidden.
  final String text;
  final ReadResult result;

  /// Gmail's id for the PDF of a card statement, which `statements.dart` reads (CC18).
  final String? pdf;
}

/// What one run found, and where the next run starts. The caller keeps all of it.
class GmailRun {
  const GmailRun({
    required this.emails,
    required this.read,
    required this.limited,
    required this.more,
    required this.syncedTo,
    required this.coveredFrom,
  });

  final List<NewEmail> emails;

  /// How many emails were looked at, the ones that weren't payments included.
  final int read;

  /// True when Google wants a pause first. What was read until then is in [emails].
  final bool limited;

  /// True when mail is still waiting for the next run.
  final bool more;

  /// Pass both to the next run.
  final DateTime syncedTo;
  final DateTime coveredFrom;
}

/// The same search as MONEY_MAIL in server/google.ts. A test keeps the two the same.
const moneyMail =
    '({BDT Tk Taka ৳ amount USD EUR GBP INR SAR AED QAR KWD OMR BHD SGD MYR THB IDR LKR NPR PKR MVR CNY HKD JPY KRW TRY '
    'CAD AUD NZD CHF} {transaction debited credited payment transferred withdrawn purchase spent charged paid sent '
    'received deposited} -in:sent -in:drafts -in:chats -category:promotions) OR (in:sent subject:"Sumbeam SMS")';

/// Card statements that come as a PDF (CC18). Only the device reads them, so the server's search has no such part.
const _statementMail =
    '(has:attachment filename:pdf {statement e-statement estatement bill} -in:sent -in:drafts -category:promotions)';

const _batch = 100; // emails in one run
const _parallel = 10;
const _overlap = Duration(minutes: 10); // mail can arrive a little late
const _askAboutCash = Duration(days: 14); // nobody remembers what they paid in cash long ago

class GmailReader {
  GmailReader(this.accessToken, this.client);

  /// Gives a fresh access token, for example from the server's /pass.
  final Future<String> Function() accessToken;
  final http.Client client;

  /// Fetches the money emails from [start] on that aren't in [seen] yet.
  /// New mail comes first, from the oldest to the newest. Then, if [start] moved back, older mail follows, from the
  /// newest to the oldest. So what is read never has a gap, and a run that stops goes on where it ended.
  /// Leave [syncedTo] and [coveredFrom] empty the first time, and then pass what the last run returned.
  Future<GmailRun> fetch({
    required DateTime start,
    DateTime? syncedTo,
    DateTime? coveredFrom,
    Set<String> seen = const {},
    DateTime? now,
  }) async {
    final today = now ?? DateTime.now().toUtc();
    final access = await accessToken();
    // Also when the person moved the start past what the first run had reached.
    final isFirst = syncedTo == null || syncedTo.isBefore(start);
    final from = isFirst ? start : syncedTo.subtract(_overlap);
    final known = {...seen};
    final emails = <NewEmail>[];
    var looked = 0;
    var limited = false;

    /// Null when Google wants a pause.
    Future<T?> unlessLimited<T>(Future<T> work) async {
      try {
        return await work;
      } on _Limit {
        limited = true;
        return null;
      }
    }

    /// Reads the ones not seen yet, up to the limit of one run. Returns how many are left, and when the first and last came.
    Future<({int left, int? oldest, int newest})> readSome(List<String> ids) async {
      final waiting = ids.where((id) => !known.contains(id)).toList();
      final batch = waiting.take(_batch - looked).toList();
      final times = <int>[];
      var done = 0;
      for (var i = 0; i < batch.length; i += _parallel) {
        final some = batch.skip(i).take(_parallel);
        final mails = await unlessLimited(
          Future.wait(some.map((id) => _get(access, 'messages/${Uri.encodeComponent(id)}?format=full'))),
        );
        if (mails == null) break;
        done += mails.length;
        for (final mail in mails.nonNulls) {
          final at = DateTime.fromMillisecondsSinceEpoch(int.parse(mail['internalDate']! as String), isUtc: true);
          times.add(at.millisecondsSinceEpoch);
          final email = _readOne(mail, at);
          if (email == null) continue;
          if (email.result case Understood(:final reading)
              when reading.isCash && today.difference(at) > _askAboutCash) {
            continue;
          }
          known.add(email.id);
          emails.add(email);
        }
      }
      looked += done;
      // Not a big start number for the oldest: the web counts shifts in 32 bits, so 1 << 52 would be 1970.
      return (
        left: waiting.length - done,
        oldest: times.isEmpty ? null : times.reduce(min),
        newest: times.fold(0, max),
      );
    }

    final newMail = await readSome((await unlessLimited(list(access, from)) ?? []).reversed.toList());
    final moreNew = limited || newMail.left > 0;
    // The next run starts a second before the end of this batch. Starting earlier could find the same unsaved mail for ever.
    final nextSyncedTo = moreNew
        ? DateTime.fromMillisecondsSinceEpoch(
            max(newMail.newest, from.millisecondsSinceEpoch),
            isUtc: true,
          ).add(_overlap - const Duration(seconds: 1))
        : today;

    var covered = isFirst || coveredFrom == null ? start : coveredFrom;
    if (!moreNew && start.isBefore(covered) && looked < _batch) {
      final listed = await unlessLimited(list(access, start, covered));
      if (listed != null) {
        final older = await readSome(listed);
        if (older.left == 0) {
          covered = start;
        } else if (older.oldest case final oldest? when oldest < covered.millisecondsSinceEpoch) {
          covered = DateTime.fromMillisecondsSinceEpoch(oldest, isUtc: true);
        }
      }
    }
    return GmailRun(
      emails: emails,
      read: looked,
      limited: limited,
      more: moreNew || start.isBefore(covered),
      syncedTo: nextSyncedTo,
      coveredFrom: covered,
    );
  }

  /// Gmail ids, newest first. Gmail counts whole seconds, so [before] itself is included.
  Future<List<String>> list(String access, DateTime after, [DateTime? before]) async {
    int seconds(DateTime at) => at.millisecondsSinceEpoch ~/ 1000;
    final when = 'after:${seconds(after)}${before == null ? '' : ' before:${seconds(before) + 1}'}';
    final ids = <String>[];
    String? page;
    do {
      final query = {'q': '$moneyMail OR $_statementMail $when', 'maxResults': '500', 'pageToken': ?page};
      final res = await _get(access, 'messages?${Uri(queryParameters: query).query}');
      for (final message in res?['messages'] as List<Object?>? ?? const []) {
        ids.add((message! as Map<String, Object?>)['id']! as String);
      }
      page = res?['nextPageToken'] as String?;
    } while (page != null);
    return ids;
  }

  /// Only the email's Message-ID header, which Gmail's search can find. Null when the email is gone.
  Future<String?> messageId(String id) async {
    final m = await _get(
      await accessToken(),
      'messages/${Uri.encodeComponent(id)}?format=metadata&metadataHeaders=Message-ID',
    );
    if (m case {'payload': {'headers': final List<Object?> headers}}) {
      for (final h in headers.cast<Map<String, Object?>>()) {
        if ('${h['name']}'.toLowerCase() == 'message-id') return h['value'] as String?;
      }
    }
    return null;
  }

  /// Null when the email was deleted since it was listed.
  /// The bytes of one attachment. Null when Gmail no longer has it.
  Future<Uint8List?> attachment(String gmailId, String attachmentId) async {
    final path = 'messages/${Uri.encodeComponent(gmailId)}/attachments/${Uri.encodeComponent(attachmentId)}';
    final data = (await _get(await accessToken(), path))?['data'] as String?;
    return data == null ? null : base64Url.decode(base64Url.normalize(data));
  }

  Future<Map<String, Object?>?> _get(String access, String path) async {
    for (var attempt = 0; ; attempt++) {
      final res = await client.get(
        Uri.parse('https://gmail.googleapis.com/gmail/v1/users/me/$path'),
        headers: {'authorization': 'Bearer $access'},
      );
      final status = res.statusCode;
      if (status >= 200 && status < 300) return jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, Object?>;
      if (status == 404) return null;
      if (status == 401) throw GmailReconnect();
      final why = _reasonOf(res);
      final problem = 'Gmail answered $status $why.';
      // A minute's worth is used up, so asking again right away can't work.
      if (why == 'rateLimitExceeded' || why == 'userRateLimitExceeded') throw _Limit(problem);
      if (status != 429 && status < 500) throw GmailProblem(problem);
      if (attempt == 3) throw status == 429 ? _Limit(problem) : GmailProblem(problem);
      await Future<void>.delayed(Duration(milliseconds: 500 * (1 << attempt)));
    }
  }
}

/// Google's own short word for what went wrong, such as "rateLimitExceeded". Nothing else of its answer is kept.
String _reasonOf(http.Response res) {
  try {
    if (jsonDecode(res.body) case {'error': {'errors': [{'reason': final String reason}, ...]}}
        when RegExp(r'^\w{1,60}$').hasMatch(reason)) {
      return reason;
    }
  } on FormatException {
    // not JSON
  }
  return 'without a reason';
}

/// Turns one Gmail message into what may be saved, as reader/web/server.dart does for the server. Null when nothing should be kept.
NewEmail? _readOne(Map<String, Object?> mail, DateTime receivedAt) {
  try {
    if (forwardedSms(mail, receivedAt) case final sms?) {
      final text = maskLongNumbers(cleanText(sms.text));
      final result = read(text, sms.receivedAt);
      if (!isWorthSaving(text, result)) return null;
      return NewEmail(
        id: mail['id']! as String,
        channel: 'sms',
        sender: sms.sender,
        senderName: '',
        receivedAt: sms.receivedAt,
        text: partToKeep(text, result),
        result: result,
      );
    }
    final text = maskLongNumbers(emailText(mail));
    final result = read(text, receivedAt);
    final pdf = statementPdf(mail, text);
    if (pdf == null && !isWorthSaving(text, result)) return null;
    return NewEmail(
      id: mail['id']! as String,
      sender: emailSender(mail),
      senderName: emailSenderName(mail),
      receivedAt: receivedAt,
      text: partToKeep(text, result),
      result: result,
      pdf: pdf,
    );
  } catch (_) {
    // One email the reader trips over must not keep every later one from arriving.
    return null;
  }
}

/// Opens one email in Gmail, in the account it came to, as `gmailLink` in `server/google.ts`. Gmail's own address for
/// an email can't be made from the API's id, and `#all/<id>` works only in a Gmail tab that is open already.
String gmailLink(String account, String messageId) {
  final id = messageId.replaceAll(RegExp(r'^<|>$'), '');
  return 'https://mail.google.com/mail/?authuser=${Uri.encodeComponent(account)}#search/rfc822msgid:${Uri.encodeComponent(id)}';
}
