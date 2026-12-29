import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';

import '../recovery/locked_key.dart';
import '../recovery/paper_key.dart';
import '../recovery/passkey.dart';
import '../look/words.dart';
import '../money/money_store.dart';
import '../server/server.dart';
import '../server/server_scope.dart';
import '../setup/setup_page.dart';
import '../shared/big_button.dart';
import '../shared/link_button.dart';
import '../shared/open_page.dart';
import '../shared/room.dart';
import '../shared/text_box.dart';
import 'hand_over.dart';
import 'qr_picture.dart';

/// Opens [NewDevicePage]. Once the data is here, it shows it and calls [onAdded].
void openNewDevicePage(BuildContext context, {VoidCallback? onAdded}) {
  final (server, store) = (ServerScope.of(context), MoneyScope.read(context));
  openFullPage(
    context,
    Builder(
      builder: (page) => NewDevicePage(
        onBack: () => Navigator.of(page).pop(),
        onAdded: () async {
          if (page.mounted) Navigator.of(page).pop();
          onAdded?.call();
          try {
            store.show(await server.loadMoney());
          } on ServerProblem {
            // It shows the next time Sumbeam catches up.
          }
          store.say('This device syncs now');
        },
      ),
    ),
  );
}

/// A new device of someone who syncs already (P16): it shows a QR code for a device already in to scan, or opens the
/// data with the way back in, when no other device is at hand (P17).
class NewDevicePage extends StatefulWidget {
  const NewDevicePage({super.key, required this.onBack, required this.onAdded, this.rounds = passcodeRounds});

  final VoidCallback onBack;

  /// Called once the data key is here and the data has arrived.
  final VoidCallback onAdded;

  /// Fewer only in tests.
  final int rounds;

  @override
  State<NewDevicePage> createState() => _NewDevicePageState();
}

class _NewDevicePageState extends State<NewDevicePage> {
  NewDevice? _waiting;
  LockedKey? _locked;
  Timer? _looking;
  var _isTyping = false;
  var _isBusy = false;
  String? _problem;
  final _typed = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    final server = ServerScope.of(context);
    final waiting = await NewDevice.start();
    final locked = await server.lockedWayBack().catchError((_) => null, test: (e) => e is ServerProblem);
    if (!mounted) return;
    setState(() {
      _waiting = waiting;
      _locked = locked;
    });
    // The other device needs a moment to scan and say yes. Without internet, it looks again the next time.
    _looking = Timer.periodic(const Duration(seconds: 3), (_) async {
      if (_isBusy) return;
      try {
        if (await server.tookKey(waiting)) _added();
      } on ServerProblem {
        // Looks again in a moment.
      }
    });
  }

  void _added() {
    _looking?.cancel();
    if (mounted) widget.onAdded();
  }

  @override
  void dispose() {
    _looking?.cancel();
    _typed.dispose();
    super.dispose();
  }

  Future<void> _useWayBack() async {
    final locked = _locked!;
    if (locked.way != WayBack.passkey) return setState(() => _isTyping = true);
    setState(() {
      _isBusy = true;
      _problem = null;
    });
    final secret = await passkeySecret(locked.passkeyId ?? '');
    await _open(secret, problem: 'Your passkey didn’t open it. Try again.');
  }

  Future<void> _openTyped() async {
    final locked = _locked!;
    final secret = locked.way == WayBack.paper ? readPaperKey(_typed.text) : utf8.encode(_typed.text);
    setState(() {
      _isBusy = true;
      _problem = null;
    });
    await _open(
      secret,
      problem: locked.way == WayBack.paper
          ? 'That key doesn’t open your data.'
          : 'That passcode doesn’t open your data.',
    );
  }

  Future<void> _open(List<int>? secret, {required String problem}) async {
    final server = ServerScope.of(context);
    // On the web a passcode holds the page still for up to 8 seconds, so the button must say so first.
    await WidgetsBinding.instance.endOfFrame;
    final key = secret == null ? null : await openKey(_locked!, secret, rounds: widget.rounds);
    if (key == null) {
      if (mounted) {
        setState(() {
          _isBusy = false;
          _problem = problem;
        });
      }
      return;
    }
    try {
      await server.useDataKey(key);
      _added();
    } on ServerProblem catch (no) {
      if (mounted) {
        setState(() {
          _isBusy = false;
          _problem = no.message;
        });
      }
    }
  }

  String get _wayName => switch (_locked?.way) {
    WayBack.passkey => 'passkey',
    WayBack.passcode => 'passcode',
    _ => 'recovery key',
  };

  @override
  Widget build(BuildContext context) {
    final device = RoomScope.deviceName(context);
    if (_isTyping) {
      final isPaper = _locked!.way == WayBack.paper;
      return SetupPage(
        onBack: () => setState(() {
          _isTyping = false;
          _problem = null;
        }),
        title: 'Type your $_wayName',
        text: isPaper ? 'The 32 letters you wrote down' : '8 or more letters or digits',
        problem: _problem,
        mayFail: true,
        buttons: [BigButton(_isBusy ? 'Opening my data…' : 'Open my data', onTap: _isBusy ? null : _openTyped)],
        children: [
          TextBox(
            controller: _typed,
            label: isPaper ? 'Recovery key' : 'Passcode',
            hint: isPaper ? 'K7QM 2XWD …' : 'Passcode',
            isSecret: !isPaper,
            onChanged: () {
              if (_problem != null) setState(() => _problem = null);
            },
          ),
        ],
      );
    }
    final waiting = _waiting;
    return SetupPage(
      onBack: widget.onBack,
      title: 'Add this $device',
      text: 'Scan this with the camera of a phone that has Sumbeam',
      problem: _problem,
      mayFail: true,
      buttons: [
        // Always there, so nothing moves when the way back in is known.
        LinkButton('No other device? Use your $_wayName', onTap: _locked == null || _isBusy ? () {} : _useWayBack),
      ],
      children: [
        if (waiting == null) const SizedBox(height: 240) else QrPicture(waiting.link(Uri.base, device)),
        // The same digits show on the other device. A dash for each until the key is made, so nothing moves.
        Semantics(
          label: waiting == null ? null : 'Code ${waiting.code(device)}',
          excludeSemantics: true,
          child: Words(
            waiting?.code(device) ?? '–––\u00A0–––',
            size: WordSize.title,
            heavy: true,
            align: TextAlign.center,
          ),
        ),
      ],
    );
  }
}
