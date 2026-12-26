import 'dart:async';

import 'package:flutter/widgets.dart';

import '../look/look.dart';
import '../look/words.dart';
import '../money/days.dart';
import '../server/server.dart';
import '../server/server_scope.dart';
import 'setup_page.dart';

/// Counts up while the server reads the last 90 days of emails.
class ReadingPage extends StatefulWidget {
  const ReadingPage({super.key, required this.onDone, required this.onStopped});

  final VoidCallback onDone;
  final void Function(Object why) onStopped;

  @override
  State<ReadingPage> createState() => _ReadingPageState();
}

class _ReadingPageState extends State<ReadingPage> {
  static const _bars = [30, 44, 26, 60, 38, 72, 30, 52, 40, 34, 58, 28, 90, 46, 36, 64, 32, 50, 42, 76, 30, 56, 38, 48];

  late final StreamSubscription<EmailProgress> _listening;
  EmailProgress? _progress;

  @override
  void initState() {
    super.initState();
    _listening = ServerScope.of(context).readEmails().listen(
      (progress) => setState(() => _progress = progress),
      onError: (Object why) => widget.onStopped(why),
      onDone: widget.onDone,
      cancelOnError: true,
    );
  }

  @override
  void dispose() {
    _listening.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final progress = _progress;
    final share = progress?.share ?? 0;
    return SetupPage(
      part: 1,
      title: 'Reading your bank emails',
      text: 'Gmail lets Sumbeam read about 100 a minute, so this can take a few minutes. Keep Sumbeam open.',
      children: [
        Semantics(
          liveRegion: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ShrinkToFit(child: Words('${progress?.found ?? 0}', size: WordSize.huge, heavy: true)),
              Paragraph(
                progress == null ? 'bank emails so far' : 'bank emails so far, up to ${progress.upTo.longName}',
                color: look.quietInk,
              ),
            ],
          ),
        ),
        Semantics(
          label: '${(share * 100).round()} percent done',
          child: SizedBox(
            height: 90,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: 4,
              children: [
                for (final (i, height) in _bars.indexed)
                  Expanded(
                    child: Container(
                      height: height.toDouble(),
                      decoration: BoxDecoration(
                        color: i < _bars.length * share ? look.income[2].color : look.line,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
