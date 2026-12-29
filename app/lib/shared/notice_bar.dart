import 'dart:async';

import 'package:flutter/widgets.dart';

import '../look/look.dart';
import '../look/words.dart';
import '../money/money_store.dart';
import 'tap_area.dart';

/// Says what just happened, with Undo. It goes away by itself after a while.
class NoticeBar extends StatefulWidget {
  const NoticeBar({super.key});

  @override
  State<NoticeBar> createState() => _NoticeBarState();
}

class _NoticeBarState extends State<NoticeBar> {
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final store = MoneyScope.of(context);
    _timer?.cancel();
    // Screen reader users need longer to reach Undo, so for them it stays until the next change.
    if (store.notice != null && !MediaQuery.accessibleNavigationOf(context)) {
      _timer = Timer(const Duration(seconds: 8), store.clearNotice);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = MoneyScope.of(context);
    final look = Look.of(context);
    final notice = store.notice;
    if (notice == null) return const SizedBox();
    return Container(
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.fromLTRB(16, 4, 6, 4),
      decoration: BoxDecoration(color: look.ink, borderRadius: BorderRadius.circular(look.corner)),
      child: Row(
        spacing: 12,
        children: [
          Expanded(
            child: Semantics(liveRegion: true, child: Paragraph(notice, color: look.page)),
          ),
          if (store.yes case final yes?) _button(look, 'Yes', yes),
          if (store.canUndo) _button(look, 'Undo', store.undo),
        ],
      ),
    );
  }

  Widget _button(Look look, String name, VoidCallback onTap) => TapArea(
    onTap: onTap,
    label: name,
    child: Container(
      constraints: const BoxConstraints(minHeight: 44, minWidth: 56),
      alignment: Alignment.center,
      child: Words(name, heavy: true, color: look.page),
    ),
  );
}
