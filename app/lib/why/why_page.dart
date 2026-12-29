import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/service_logo.dart';
import '../look/words.dart';
import '../money/account.dart';
import '../money/days.dart';
import '../money/entry.dart';
import '../money/money_store.dart';
import '../money/taka.dart';
import '../server/server.dart';
import '../server/server_scope.dart';
import '../shared/account_icon.dart';
import '../shared/big_button.dart';
import '../shared/detail_page.dart';
import '../shared/link_button.dart';
import '../shared/small_parts.dart';
import 'reasons.dart';
import 'why_message.dart';

/// Shows a message that an account or entry was read from, with the words that were used, so the person can check it.
class WhyPage extends StatefulWidget {
  /// About [part], which is [whole] itself or was merged into it.
  const WhyPage.account(Account this.whole, Account this.part, {super.key}) : entry = null;
  const WhyPage.entry(Entry this.entry, {super.key}) : whole = null, part = null;

  final Account? whole;
  final Account? part;
  final Entry? entry;

  @override
  State<WhyPage> createState() => _WhyPageState();
}

class _WhyPageState extends State<WhyPage> {
  /// The latest first.
  late final List<String> _ids = widget.entry?.messages ?? widget.part!.found.messages;
  int _at = 0;

  /// Null until the server has answered.
  WhyMessage? _message;
  String? _problem;

  /// The last message stays until the next one is here, so nothing jumps.
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final at = _at;
    setState(() {
      _isLoading = true;
      _problem = null;
    });
    try {
      final message = await ServerScope.of(context).why(_ids[at]);
      if (mounted) setState(() => _message = message);
    } on ServerProblem catch (problem) {
      if (mounted) setState(() => _problem = problem.message);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _next() {
    _at = (_at + 1) % _ids.length;
    _load();
  }

  String get _subtitle {
    if (widget.entry case final entry?) return '${showTaka(entry.wholeAmount)}, ${entry.name}, read from this message.';
    final part = widget.part!;
    final about = part.endings.isEmpty ? part.name : 'the number ending ${part.endings.join(' or ')}';
    return _ids.length == 1 ? 'The only message about $about.' : 'One of ${part.found.text} about $about.';
  }

  @override
  Widget build(BuildContext context) {
    final message = _message;
    return DetailPage(
      title: widget.entry == null ? 'Why it’s here' : 'Why this entry',
      subtitle: _subtitle,
      children: [
        if (message != null) ..._about(message) else if (_problem == null) const Paragraph('Looking…'),
        if (_problem case final problem?) ...[Paragraph(problem), LinkButton('Try again', onTap: _load)],
        if (_ids.length > 1 && _problem == null)
          BigButton(
            message?.isSms ?? false ? 'See another SMS' : 'See another email',
            isMain: false,
            onTap: _isLoading ? null : _next,
          ),
      ],
    );
  }

  List<Widget> _about(WhyMessage message) {
    final reasons = widget.entry == null
        ? whyAccount(message, widget.whole!, widget.part!)
        : whyEntry(message, MoneyScope.of(context).now);
    final sender = reasons.fromSender;
    final first = sender == null ? 1 : 2;
    final what = message.isSms ? 'SMS' : 'email';
    return [
      _MessageCard(message, reasons),
      ListCard(
        children: [
          CardHeading(message.text == null ? 'What Sumbeam kept from it' : 'What Sumbeam used'),
          if (sender != null) _ReasonRow(1, sender.words, sender.why),
          for (final (i, reason) in reasons.inText.indexed) _ReasonRow(first + i, reason.piece.words, reason.why),
          if (message.sender.isEmpty && widget.entry == null)
            const _Quiet('This SMS came without a sender, so there was no name to use.'),
          if (reasons.isEmpty)
            _Quiet(
              message.text == null
                  ? 'This $what was read before Sumbeam kept the words it used.'
                  : 'No words in this $what stand out.',
            ),
        ],
      ),
    ];
  }
}

class _Quiet extends StatelessWidget {
  const _Quiet(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Paragraph(text, color: Look.of(context).quietInk),
  );
}

/// The message as it came, with a number after each piece that was used.
class _MessageCard extends StatelessWidget {
  const _MessageCard(this.message, this.reasons);

  final WhyMessage message;
  final Reasons reasons;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final small = wordsStyle(context, WordSize.small, color: look.quietInk);
    final sender = reasons.fromSender;
    final first = sender == null ? 1 : 2;
    final (text, at, gmail) = (message.text, message.receivedAt, message.openInGmail);
    final time =
        '${at.hour % 12 == 0 ? 12 : at.hour % 12}:${'${at.minute}'.padLeft(2, '0')} ${at.hour < 12 ? 'am' : 'pm'}';
    final what = message.isSms ? 'SMS' : 'email';
    return ListCard(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (message.sender.isNotEmpty)
                Text.rich(
                  TextSpan(
                    text: 'From ',
                    style: small,
                    children: _marked(context, message.sender, [
                      if (sender != null) (number: 1, start: sender.start, end: sender.end),
                    ]),
                  ),
                ),
              Text('${at.longName}, $time', style: small),
            ],
          ),
        ),
        // Takes the clock row's place, so the card keeps its height.
        if (gmail != null)
          ListRow(
            picture: const ServiceTile(ServiceLogo.gmail),
            name: 'Open in Gmail',
            detail: message.deletedOn == null
                ? 'Sumbeam never kept its text: it was over 90 days old'
                : 'Sumbeam deleted its text on ${message.deletedOn!.longName}, 90 days after it came',
            hasArrow: true,
            // A new tab on the web. On a phone, the Gmail app if it takes the link.
            onTap: () => launchUrl(Uri.parse(gmail), mode: LaunchMode.externalApplication),
          )
        else if (text == null)
          ListRow(
            icon: AppIcon.clock,
            name: message.deletedOn == null ? 'The $what’s text was never saved' : 'The $what’s text is deleted',
            detail: message.deletedOn == null
                ? 'It was over 90 days old when it was read'
                : 'That was on ${message.deletedOn!.longName}, 90 days after it came',
          )
        else
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: look.line)),
            ),
            child: Text.rich(
              TextSpan(
                style: wordsStyle(context, WordSize.body).copyWith(height: 1.7),
                children: _marked(context, text, [
                  for (final (i, (:piece, why: _)) in reasons.inText.indexed)
                    if ((piece.start, piece.end) case (final start?, final end?))
                      (number: first + i, start: start, end: end),
                ]),
              ),
            ),
          ),
      ],
    );
  }

  static List<InlineSpan> _marked(BuildContext context, String text, List<({int number, int start, int end})> marks) {
    final look = Look.of(context);
    final spans = <InlineSpan>[];
    var done = 0;
    for (final (:number, :start, :end) in [...marks]..sort((a, b) => a.start - b.start)) {
      // Never cut text off, whatever the places say.
      if (start < done || end <= start || end > text.length) continue;
      spans
        ..add(TextSpan(text: text.substring(done, start)))
        ..add(
          TextSpan(
            text: text.substring(start, end),
            style: TextStyle(
              color: look.ink,
              fontWeight: FontWeight.w700,
              backgroundColor: look.tint,
              decoration: TextDecoration.underline,
              decorationColor: look.ink,
              decorationThickness: 2,
            ),
          ),
        )
        ..add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(padding: const EdgeInsets.only(left: 3), child: _Number(number)),
          ),
        );
      done = end;
    }
    return [...spans, TextSpan(text: text.substring(done))];
  }
}

class _ReasonRow extends StatelessWidget {
  const _ReasonRow(this.number, this.words, this.why);

  final int number;
  final String words;
  final String why;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: look.line)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            _Number(number),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('“$words”', style: wordsStyle(context, WordSize.body, heavy: true)),
                  Text(why, style: wordsStyle(context, WordSize.small, color: look.quietInk)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Number extends StatelessWidget {
  const _Number(this.number);

  final int number;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Container(
      constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(color: look.ink, borderRadius: BorderRadius.circular(10)),
      child: Words('$number', size: WordSize.small, heavy: true, color: look.page, align: TextAlign.center),
    );
  }
}
