import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/service_logo.dart';
import '../look/words.dart';
import '../shared/above_buttons.dart';
import '../shared/account_icon.dart';
import '../shared/bottom_bar.dart';
import '../shared/notice_bar.dart';
import '../shared/page_frame.dart';
import '../shared/small_parts.dart';
import '../shared/small_window.dart';
import '../shared/tap_area.dart';

/// Every page of the setup looks like this: how far you are, a title, what it is about, and the buttons.
class SetupPage extends StatelessWidget {
  const SetupPage({
    super.key,
    this.part,
    this.onBack,
    this.icon,
    this.picture,
    required this.title,
    this.text,
    this.problem,
    this.mayFail = false,
    this.children = const [],
    this.buttons = const [],
    this.hasNumberKeys = false,
  });

  /// Which of the three parts this is. Null before and after them.
  final int? part;

  /// Null when there is nothing to go back to.
  final VoidCallback? onBack;

  /// With an icon, the page is short and sits in the middle.
  final AppIcon? icon;

  /// Instead of an icon, for the first page. Its title is then as large as an amount.
  final Widget? picture;
  final String title;
  final String? text;

  /// What went wrong, if anything did.
  final String? problem;

  /// Keeps room for [problem] on a page where one can appear, so nothing moves when it does.
  final bool mayFail;
  final List<Widget> children;
  final List<Widget> buttons;

  /// Whether the large number keys are the [buttons].
  final bool hasNumberKeys;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final onBack = this.onBack;
    final keyboard = InWindow.of(context) ? 0.0 : MediaQuery.viewInsetsOf(context).bottom;
    return PageFrame(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          pageTop(context) - 12,
          20,
          keyboard > 0 ? keyboard + 12 : MediaQuery.paddingOf(context).bottom + 16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (part case final part?) _Parts(done: part),
            if (onBack != null) Align(alignment: Alignment.centerLeft, child: _Back(onBack)),
            Expanded(
              child: AboveButtons(
                hasNumberKeys: hasNumberKeys,
                // On a phone, a short page is as tall as its place, so its middle is the middle of the screen.
                content: LayoutBuilder(
                  builder: (_, place) => SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: AboveButtons.isWide(context) ? 0 : place.maxHeight - 32),
                      child: Column(
                        mainAxisAlignment: icon == null && picture == null
                            ? MainAxisAlignment.start
                            : MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 20,
                        children: [
                          ?picture,
                          if (icon case final icon?) _Badge(icon, look),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: 6,
                            children: [
                              Semantics(
                                header: true,
                                child: picture == null
                                    ? Text(title, style: wordsStyle(context, WordSize.title, heavy: true))
                                    : ShrinkToFit(child: Words(title, size: WordSize.huge, heavy: true)),
                              ),
                              if (text case final text?) Paragraph(text, color: look.quietInk),
                            ],
                          ),
                          ...children,
                          if (mayFail || problem != null)
                            ConstrainedBox(
                              // Two lines, which is as long as they get on a phone. A wide window has room for it on one.
                              constraints: BoxConstraints(
                                minHeight: mayFail
                                    ? MediaQuery.textScalerOf(context).scale(AboveButtons.isWide(context) ? 21 : 42)
                                    : 0,
                              ),
                              child: Align(
                                alignment: Alignment.topLeft,
                                heightFactor: 1,
                                child: problem == null ? null : ProblemLine(problem!),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                buttons: [
                  const NoticeBar(),
                  const SizedBox(height: 8),
                  Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: buttons),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What went wrong, with the dot that asks for attention. A screen reader says it at once.
class ProblemLine extends StatelessWidget {
  const ProblemLine(this.problem, {super.key});

  final String problem;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Row(
      spacing: 10,
      children: [
        const AlertDot(size: 10),
        Expanded(child: Text(problem, style: wordsStyle(context, WordSize.body, heavy: true))),
      ],
    ),
  );
}

/// A line in a card that tells one thing, with an icon or a number in front.
class FactRow extends StatelessWidget {
  const FactRow(this.name, this.detail, {super.key, this.icon, this.logo, this.number, this.needsAnswer = false});

  final String name;
  final String detail;
  final AppIcon? icon;

  /// In the place of [icon], for a row about one service.
  final ServiceLogo? logo;

  /// For steps to follow in order.
  final int? number;
  final bool needsAnswer;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            if (logo case final logo?)
              ServiceTile(logo, size: 34)
            else
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: look.box(look.tint, outlineWidth: 1.5),
                child: number == null
                    ? LineIcon(icon!, size: 20, color: look.ink)
                    : ShrinkToFit(child: Words('$number', heavy: true)),
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: wordsStyle(context, WordSize.body, heavy: true)),
                  if (detail.isNotEmpty)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 6,
                      children: [
                        // Beside the first line, however many there are.
                        if (needsAnswer) const Padding(padding: EdgeInsets.only(top: 7), child: AlertDot()),
                        Expanded(child: Paragraph(detail, color: look.quietInk)),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Parts extends StatelessWidget {
  const _Parts({required this.done});

  final int done;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return Semantics(
      label: 'Part $done of 3',
      child: Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 8),
        child: Row(
          spacing: 4,
          children: [
            for (var part = 1; part <= 3; part++)
              Expanded(
                child: Container(
                  height: 6,
                  decoration: BoxDecoration(
                    color: part <= done ? look.main.color : look.line,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Back extends StatelessWidget {
  const _Back(this.onTap);

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TapArea(
    onTap: onTap,
    label: 'Back',
    child: SizedBox(
      height: 44,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          LineIcon(AppIcon.left, size: 22, color: Look.of(context).ink, thickness: 2),
          const Words('Back', heavy: true),
        ],
      ),
    ),
  );
}

class _Badge extends StatelessWidget {
  const _Badge(this.icon, this.look);

  final AppIcon icon;
  final Look look;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: Container(
      width: 64,
      height: 64,
      alignment: Alignment.center,
      decoration: look.box(look.income.last.color),
      child: LineIcon(icon, size: 32, color: look.income.last.text),
    ),
  );
}
