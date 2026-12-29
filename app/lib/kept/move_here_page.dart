import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/words.dart';
import '../money/taka.dart';
import '../setup/setup_page.dart';
import '../shared/big_button.dart';
import '../shared/progress_bar.dart';
import '../shared/same_height.dart';
import 'move_step.dart';

/// "Moving your money here": one page for the whole move, as Mahin drew it. Only the words and the middle change.
/// It shows [step], and the buttons only tell the move code what was tapped. The page itself moves nothing.
// ponytail: the screen isn't kept awake while moving yet. The move code adds that with its plugin.
class MoveHerePage extends StatelessWidget {
  const MoveHerePage({
    super.key,
    required this.step,
    required this.onUnlock,
    required this.onStart,
    required this.onTryAgain,
    required this.onStop,
    required this.onOpen,
  });

  final ValueListenable<MoveStep> step;
  final VoidCallback onUnlock;
  final VoidCallback onStart;
  final VoidCallback onTryAgain;

  /// Cancel while moving, or Later after it stopped.
  final VoidCallback onStop;
  final VoidCallback onOpen;

  /// Each line the progress may say, so the line keeps the room of the longest.
  static const _paused = 'Paused. Nothing is lost. Open Sumbeam to go on.';
  static const _lines = [
    _paused,
    'Downloading…',
    'Locking…',
    'Checking…',
    'It stopped at 100%. Your money is still safe online.',
  ];

  // `digits` takes poisha.
  static String _count(int count, String one, String many) => '${digits(count * 100)} ${count == 1 ? one : many}';

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: step,
    builder: (context, step, _) => switch (step) {
      UnlockToMove() => _page(
        title: 'Unlock to move your money here',
        button: BigButton('Unlock', onTap: onUnlock),
      ),
      ReadyToMove() => _page(
        title: 'Keep Sumbeam open and your phone unlocked',
        text: 'About 2 minutes. Plug in if your battery is low.',
        button: BigButton('Start moving', onTap: onStart),
      ),
      Moving(:final share, :final part, :final isPaused) => _progress(
        share,
        isPaused
            ? _paused
            : switch (part) {
                MovePart.downloading => 'Downloading…',
                MovePart.locking => 'Locking…',
                MovePart.checking => 'Checking…',
              },
        isStopped: false,
      ),
      MoveStopped(:final share) => _progress(
        share,
        'It stopped at ${(share * 100).round()}%. Your money is still safe online.',
        isStopped: true,
      ),
      Moved(:final entries, :final accounts) => _page(
        title: 'Your money is on this phone now',
        text: 'Locked with your data key. Our server keeps only locked copies.',
        middle: [
          Words('${_count(entries, 'entry', 'entries')}, ${_count(accounts, 'account', 'accounts')}', heavy: true),
        ],
        button: BigButton('Open Sumbeam', onTap: onOpen),
      ),
    },
  );

  Widget _page({required String title, String? text, List<Widget> middle = const [], required Widget button}) =>
      SetupPage(icon: AppIcon.phone, title: title, text: text, buttons: [button], children: middle);

  /// The bar, the line and Cancel stay in their places while the move goes on. Try again has its room kept.
  Widget _progress(double share, String line, {required bool isStopped}) => SetupPage(
    icon: AppIcon.phone,
    title: 'Moving your money here',
    buttons: [
      Visibility(
        visible: isStopped,
        maintainSize: true,
        maintainAnimation: true,
        maintainState: true,
        child: BigButton('Try again', onTap: onTryAgain),
      ),
      BigButton(isStopped ? 'Later' : 'Cancel', isMain: false, onTap: onStop),
    ],
    children: [
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ProgressBar(share),
          SteadyText(line, others: _lines),
        ],
      ),
    ],
  );
}
