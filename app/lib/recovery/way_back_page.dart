import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../look/icons.dart';
import '../look/look.dart';
import '../look/words.dart';
import '../settings/save_file.dart';
import '../setup/setup_page.dart';
import '../shared/big_button.dart';
import '../shared/pick_one.dart';
import '../shared/text_box.dart';
import 'locked_key.dart';
import 'paper_key.dart';
import 'passkey.dart';

/// "A way back in": the person picks how to open their data when every device is lost, and the data key is locked
/// with it. Going back from a later step keeps what was picked and typed.
class WayBackPage extends StatefulWidget {
  const WayBackPage({
    super.key,
    required this.dataKey,
    required this.hasPasskey,
    required this.onBack,
    required this.onLocked,
    this.memory = passcodeMemory,
  });

  final List<int> dataKey;

  /// False where this device can't lock data with a passkey. The choice is then not shown.
  final bool hasPasskey;
  final VoidCallback onBack;
  final Future<void> Function(LockedKey locked) onLocked;

  /// Fewer only in tests.
  final int memory;

  @override
  State<WayBackPage> createState() => _WayBackPageState();
}

enum _Step { choose, passcode, paper }

class _WayBackPageState extends State<WayBackPage> {
  late WayBack _way = widget.hasPasskey ? WayBack.passkey : WayBack.passcode;
  var _step = _Step.choose;
  var _isBusy = false;
  String? _problem;
  final _passcode = TextEditingController();
  final _again = TextEditingController();
  final _paper = newPaperKey();

  @override
  void dispose() {
    _passcode.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _lock(List<int> secret, {String? passkeyId}) async {
    // On the web the passcode holds the page still for up to 8 seconds, so the button must say so first.
    await WidgetsBinding.instance.endOfFrame;
    final locked = await lockKey(widget.dataKey, _way, secret, passkeyId: passkeyId, memory: widget.memory);
    await widget.onLocked(locked);
  }

  Future<void> _go() async {
    if (_way == WayBack.passcode) return setState(() => _step = _Step.passcode);
    if (_way == WayBack.paper) return setState(() => _step = _Step.paper);
    setState(() {
      _isBusy = true;
      _problem = null;
    });
    final made = await makePasskey();
    if (!mounted) return;
    if (made == null) {
      return setState(() {
        _isBusy = false;
        _problem = 'That passkey can’t lock your data. Pick another way.';
      });
    }
    await _lock(made.secret, passkeyId: made.id);
  }

  Future<void> _choosePasscode() async {
    final passcode = _passcode.text;
    final problem = passcode.length < 8
        ? 'Use at least 8 letters or digits'
        : passcode != _again.text
        ? 'The two don’t match'
        : null;
    setState(() {
      _problem = problem;
      _isBusy = problem == null;
    });
    if (problem == null) await _lock(utf8.encode(passcode));
  }

  void _back() => setState(() {
    _step = _Step.choose;
    _problem = null;
    _isBusy = false;
  });

  Future<void> _download() async {
    try {
      await saveFile(
        'Sumbeam recovery key.txt',
        'Sumbeam recovery key\n\n$_paper\n\n'
            'If every device is lost, sign in to Sumbeam on a new one, choose "Use your recovery key" and type this in.\n'
            'With this key and your sign-in, anyone can open your money data. Keep it safe.\n',
      );
    } on PlatformException {
      // The key is still on the page, to write down.
    }
  }

  @override
  Widget build(BuildContext context) => switch (_step) {
    _Step.choose => _choosing(),
    _Step.passcode => SetupPage(
      onBack: _back,
      title: 'Choose a passcode',
      text: 'At least 8 letters or digits. Nobody can reset it.',
      problem: _problem,
      mayFail: true,
      buttons: [
        BigButton(
          _isBusy ? 'Locking with this passcode…' : 'Lock with this passcode',
          onTap: _isBusy ? null : _choosePasscode,
        ),
      ],
      children: [
        TextBox(controller: _passcode, label: 'Passcode', hint: 'Passcode', isSecret: true, onChanged: () {}),
        TextBox(controller: _again, label: 'Once more', hint: 'Once more', isSecret: true, onChanged: () {}),
      ],
    ),
    _Step.paper => SetupPage(
      onBack: _back,
      title: 'Write this down',
      text: 'Keep it somewhere safe, not on this device',
      buttons: [
        // Saving a file on a phone comes with the phone apps.
        BigButton('Download', isMain: false, onTap: _download),
        BigButton('I wrote it down', onTap: _isBusy ? null : _lockPaper),
      ],
      children: [_PaperKey(_paper)],
    ),
  };

  Future<void> _lockPaper() async {
    setState(() => _isBusy = true);
    await _lock(readPaperKey(_paper)!);
  }

  Widget _choosing() => SetupPage(
    onBack: widget.onBack,
    title: 'A way back in',
    text: 'For when every device is lost',
    problem: _problem,
    mayFail: true,
    buttons: [
      BigButton(switch (_way) {
        WayBack.passkey => 'Make a passkey',
        WayBack.passcode => 'Choose a passcode',
        WayBack.paper => 'Show the key',
      }, onTap: _isBusy ? null : _go),
    ],
    children: [
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          for (final (way, name, detail) in [
            if (widget.hasPasskey) (WayBack.passkey, 'Passkey', 'Face ID or fingerprint'),
            (WayBack.passcode, 'Passcode', 'One you remember'),
            (WayBack.paper, 'Recovery key', 'Written down or saved'),
          ])
            PickOne(
              name: name,
              detail: detail,
              isChosen: way == _way,
              onTap: _isBusy
                  ? null
                  : () => setState(() {
                      _way = way;
                      _problem = null;
                    }),
            ),
        ],
      ),
      const FactRow(
        'Nobody else can open it',
        'Lose every device and this, and nobody can bring your data back. Not even Sumbeam.',
        icon: AppIcon.lock,
      ),
    ],
  );
}

/// The recovery key in eight groups of four, two in a row, so it is easy to copy by hand.
class _PaperKey extends StatelessWidget {
  const _PaperKey(this.paperKey);

  final String paperKey;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final groups = paperKey.split(' ');
    return Semantics(
      label: 'Recovery key, ${paperKey.split('').join(' ')}',
      excludeSemantics: true,
      child: Column(
        spacing: 8,
        children: [
          for (var i = 0; i < groups.length; i += 2)
            Row(
              spacing: 8,
              children: [
                for (final group in groups.sublist(i, i + 2))
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: look.box(look.tint),
                      child: Words(group, size: WordSize.heading, heavy: true, align: TextAlign.center),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
