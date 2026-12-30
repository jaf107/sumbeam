import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:url_launcher/url_launcher.dart';

import '../lock/lock.dart';
import '../look/icons.dart';
import '../look/look.dart';
import '../money/money_store.dart';
import '../setup/device_kind.dart';
import '../setup/setup_page.dart';
import '../setup/this_device.dart';
import '../shared/big_button.dart';
import '../shared/open_page.dart';
import 'add_device.dart';
import 'hand_over.dart';

/// "Add a device" in the iPhone and Mac apps: scans the QR code that the new device shows. Each opening starts a new
/// 10 minutes, and the scan closes when they end, so the old "Open Add a device first" never shows inside it.
void openScan(BuildContext context) {
  markAddingDevice(LockScope.of(context).kept);
  openFullPage(
    context,
    Builder(
      builder: (page) => ScanPage(
        onBack: () => Navigator.of(page).pop(),
        onRead: (request) {
          Navigator.of(page).pop();
          askToAddDevice(context, request);
        },
      ),
    ),
  );
}

/// What the camera can't do. Null while it starts or runs.
enum CameraProblem { refused, none, busy }

/// The camera box. Tests give another, because a camera can't run there.
typedef CameraBox = Widget Function(ValueChanged<String> onSeen, ValueChanged<CameraProblem?> onProblem);

class ScanPage extends StatefulWidget {
  const ScanPage({super.key, required this.onBack, required this.onRead, this.camera = _camera});

  final VoidCallback onBack;
  final ValueChanged<AddRequest> onRead;
  final CameraBox camera;

  @override
  State<ScanPage> createState() => _ScanPageState();
}

Widget _camera(ValueChanged<String> onSeen, ValueChanged<CameraProblem?> onProblem) =>
    _Camera(onSeen: onSeen, onProblem: onProblem);

class _ScanPageState extends State<ScanPage> {
  CameraProblem? _problem;
  var _isNotOurs = false;
  var _isDone = false;
  late final Timer _timeUp;

  @override
  void initState() {
    super.initState();
    _timeUp = Timer(const Duration(minutes: 10), () {
      if (!mounted || _isDone) return;
      _isDone = true;
      MoneyScope.read(context).say('The scan stopped after 10 minutes');
      widget.onBack();
    });
  }

  @override
  void dispose() {
    _timeUp.cancel();
    super.dispose();
  }

  void _seen(String text) {
    if (_isDone) return;
    final request = readAddLink(Uri.tryParse(text)?.fragment ?? '');
    if (request == null) {
      if (!_isNotOurs) setState(() => _isNotOurs = true);
      return;
    }
    _isDone = true;
    widget.onRead(request);
  }

  void _cameraProblem(CameraProblem? problem) {
    if (mounted && problem != _problem) setState(() => _problem = problem);
  }

  @override
  Widget build(BuildContext context) {
    final isMac = thisDevice == DeviceKind.computer;
    return SetupPage(
      onBack: widget.onBack,
      title: 'Scan the QR code',
      text: 'Sign in on the new device. It shows a QR code.',
      mayFail: true,
      problem: switch (_problem) {
        CameraProblem.refused => 'Allow the camera in Settings',
        CameraProblem.none => isMac ? 'This Mac has no camera. Use your phone.' : 'This phone has no camera',
        CameraProblem.busy => 'Another app is using the camera',
        null => _isNotOurs ? 'Not a Sumbeam QR code' : null,
      },
      buttons: [
        // Its room is always kept: a wide window centres the page, so a button that comes would move it.
        Visibility(
          visible: _problem == CameraProblem.refused,
          maintainSize: true,
          maintainAnimation: true,
          maintainState: true,
          child: BigButton(isMac ? 'Open System Settings' : 'Open Settings', onTap: () => _openSettings(isMac)),
        ),
      ],
      children: [
        Center(
          child: Semantics(
            label: 'Scan the QR code',
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: SizedBox.square(
                dimension: 240,
                // Always there, so it keeps trying; it shows [EmptyCamera] while it can't.
                child: widget.camera(_seen, _cameraProblem),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

Future<void> _openSettings(bool isMac) => launchUrl(
  Uri.parse(isMac ? 'x-apple.systempreferences:com.apple.preference.security?Privacy_Camera' : 'app-settings:'),
);

/// The box before the picture comes, or when there is none. The same size, so nothing moves.
class EmptyCamera extends StatelessWidget {
  const EmptyCamera({super.key});

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    return ColoredBox(
      color: look.tint,
      child: Center(child: LineIcon(AppIcon.camera, size: 56, color: look.quietInk)),
    );
  }
}

/// The real camera. It tries again every 3 seconds while another app has it, and when Sumbeam comes back from
/// Settings.
class _Camera extends StatefulWidget {
  const _Camera({required this.onSeen, required this.onProblem});

  final ValueChanged<String> onSeen;
  final ValueChanged<CameraProblem?> onProblem;

  @override
  State<_Camera> createState() => _CameraState();
}

class _CameraState extends State<_Camera> with WidgetsBindingObserver {
  final _controller = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  Timer? _again;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller.addListener(_changed);
  }

  void _changed() {
    final error = _controller.value.error?.errorCode;
    final problem = switch (error) {
      null => null,
      MobileScannerErrorCode.permissionDenied => CameraProblem.refused,
      MobileScannerErrorCode.unsupported => CameraProblem.none,
      _ => CameraProblem.busy,
    };
    _again?.cancel();
    if (problem == CameraProblem.busy) _again = Timer(const Duration(seconds: 3), _start);
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.onProblem(problem));
  }

  void _start() => _controller.start().catchError((_) {});

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _controller.value.error != null) _start();
  }

  @override
  void dispose() {
    _again?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MobileScanner(
    controller: _controller,
    onDetect: (capture) {
      for (final code in capture.barcodes) {
        if (code.rawValue case final text?) widget.onSeen(text);
      }
    },
    placeholderBuilder: (_) => const EmptyCamera(),
    errorBuilder: (_, _) => const EmptyCamera(),
  );
}
