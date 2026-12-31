import 'package:flutter/widgets.dart';

import 'svg_path.dart';

/// Our own line icons, drawn on a 24 by 24 square. The letters are drawing steps, as in an SVG file.
enum AppIcon {
  home('M4 11l8-7 8 7v8a1 1 0 0 1-1 1h-4v-6H9v6H5a1 1 0 0 1-1-1z'),
  list('M8 6h12M8 12h12M8 18h12M4 6h.01M4 12h.01M4 18h.01'),
  wallet('M4 7h14a2 2 0 0 1 2 2v9a1 1 0 0 1-1 1H6a2 2 0 0 1-2-2zM4 7a2 2 0 0 1 2-2h10v2M16 13.5h.01'),
  plus('M12 5v14M5 12h14'),
  inbox('M4 13l3-8h10l3 8v5a1 1 0 0 1-1 1H5a1 1 0 0 1-1-1zM4 13h5a3 3 0 0 0 6 0h5'),
  person('M4.5 20c0-4 3.3-6.3 7.5-6.3s7.5 2.3 7.5 6.3M8.2 8a3.8 3.8 0 1 0 7.6 0a3.8 3.8 0 1 0-7.6 0'),
  right('M9 5l7 7-7 7'),
  left('M15 5l-7 7 7 7'),
  down('M5 9l7 7 7-7'),
  calendar(
    'M4 10h16M8.5 3.5v4M15.5 3.5v4M6 5.5h12a2 2 0 0 1 2 2v10.5a2 2 0 0 1-2 2h-12a2 2 0 0 1-2-2v-10.5a2 2 0 0 1 2-2z',
  ),
  chart('M5 20v-7M10 20V9M15 20v-5M20 20V5'),
  card('M3.5 10.5h17M7 15h3M5.5 6h13a2 2 0 0 1 2 2v8.5a2 2 0 0 1-2 2h-13a2 2 0 0 1-2-2v-8.5a2 2 0 0 1 2-2z'),
  food('M7 4v7M4.5 4v4a2.5 2.5 0 0 0 5 0V4M7 11v9M17 20v-6h-3V8c0-2.5 1.5-4 3-4z'),
  shopping('M6 8h12l1 12H5zM9 10V7a3 3 0 0 1 6 0v3'),
  bill('M6 4h12v16l-3-2-3 2-3-2-3 2zM9 9h6M9 13h6'),
  car('M5 16v-4l2-5h10l2 5v4zM5 12h14M7.5 16v2M16.5 16v2'),
  heart('M12 19.5l-6.8-6.7a4.3 4.3 0 0 1 6.1-6.1l.7.7.7-.7a4.3 4.3 0 0 1 6.1 6.1z'),
  ticket('M4 8h16v3a1.5 1.5 0 0 0 0 3v3H4v-3a1.5 1.5 0 0 0 0-3zM14 8v9'),
  gift('M5 12h14v8H5zM4 8h16v4H4zM12 8v12M12 8c-5 0-5-4-2.5-4S12 8 12 8s0-4 2.5-4S17 8 12 8'),

  /// A coin over an open hand, for giving to charity.
  giving(
    'M12 3a2.5 2.5 0 1 0 0 5 2.5 2.5 0 1 0 0-5M3 13h3v7H3zM6 14h4l3 1.5h2.5a1.5 1.5 0 0 1 0 3H11M6 19h9l5.2-3.1a1.5 1.5 0 0 0-1.5-2.6L15.5 15',
  ),
  people(
    'M3.5 19c0-3 2.2-5 5-5s5 2 5 5M15 14.2c3 0 5.5 1.8 5.5 4.8'
    'M5.5 8.5a3 3 0 1 0 6 0a3 3 0 1 0-6 0M13 9a2.5 2.5 0 1 0 5 0a2.5 2.5 0 1 0-5 0',
  ),
  book('M12 7c-2-1.5-5-2-8-2v13c3 0 6 .5 8 2 2-1.5 5-2 8-2V5c-3 0-6 .5-8 2zM12 7v13'),
  gear('M4 7h9M17 7h3M4 17h3M11 17h9M13 7a2 2 0 1 0 4 0a2 2 0 1 0-4 0M7 17a2 2 0 1 0 4 0a2 2 0 1 0-4 0'),
  scale('M12 5v14M8 19h8M5 7h14M5 7l-2.5 6h5zM19 7l-2.5 6h5z'),
  swap('M7 7h12l-3-3M17 17H5l3 3'),
  search('M15.5 15.5L20 20M5 11a6 6 0 1 0 12 0a6 6 0 1 0-12 0'),
  close('M6 6l12 12M18 6L6 18'),
  plane('M16 10h4a2 2 0 0 1 0 4h-4l-4 7h-3l2-7h-4l-2 2h-3l2-4-2-4h3l2 2h4l-2-7h3z'),
  bank('M4 10l8-5 8 5M5 10h14M7 10v7M12 10v7M17 10v7M4 19h16'),
  cash(
    'M5.5 7h13a2 2 0 0 1 2 2v6.5a2 2 0 0 1-2 2h-13a2 2 0 0 1-2-2v-6.5a2 2 0 0 1 2-2z'
    'M9.7 12.2a2.3 2.3 0 1 0 4.6 0a2.3 2.3 0 1 0-4.6 0',
  ),
  camera(
    'M4 8.5h3l1.5-2.5h7L17 8.5h3a1 1 0 0 1 1 1V18a1 1 0 0 1-1 1H4a1 1 0 0 1-1-1V9.5a1 1 0 0 1 1-1zM8.5 13.5a3.5 3.5 0 1 0 7 0a3.5 3.5 0 1 0-7 0',
  ),
  phone('M11 17.5h2M9 3.5h6a2 2 0 0 1 2 2v13a2 2 0 0 1-2 2h-6a2 2 0 0 1-2-2v-13a2 2 0 0 1 2-2z'),
  mail('M4 7.5l8 6 8-6M5.5 6h13a2 2 0 0 1 2 2v8.5a2 2 0 0 1-2 2h-13a2 2 0 0 1-2-2v-8.5a2 2 0 0 1 2-2z'),
  check('M5 12.5l4.5 4.5L19 7.5'),
  clock('M12 7.5V12l3 2M3.5 12a8.5 8.5 0 1 0 17 0a8.5 8.5 0 1 0-17 0'),
  message('M4 6h16v11h-9l-4 3.500V17H4z'),
  other('M6 12h.01M12 12h.01M18 12h.01'),
  note('M5 19l1-4L16 5l3 3L9 18z'),
  arrived('M12 5v14M5 12h14'),
  back('M9 7l-4 4 4 4 M5 11h9a5 5 0 0 1 0 10h-3'),
  skip('M6 6l12 12 M3.5 12.0a8.5 8.5 0 1 0 17.0 0a8.5 8.5 0 1 0 -17.0 0'),
  paint('M12 3.500c3.500 4 5.500 6.800 5.500 9.500a5.500 5.500 0 0 1-11 0C6.500 10.300 8.500 7.500 12 3.500z'),

  /// A window with a narrow strip at its left, for making the side menu narrow or wide.
  panel(
    'M5 4.5h14a1.5 1.5 0 0 1 1.5 1.5v12a1.5 1.5 0 0 1-1.5 1.5H5a1.5 1.5 0 0 1-1.5-1.5V6A1.5 1.5 0 0 1 5 4.5zM9.5 4.5v15',
  ),
  bell('M6 16v-5a6 6 0 0 1 12 0v5l1.500 2h-15zM10 20.500h4'),
  eye(
    'M3 12c2.500-4.500 5.500-6.500 9-6.500s6.500 2 9 6.500c-2.500 4.500-5.500 6.500-9 6.500S5.500 16.500 3 12z M9.5 12.0a2.5 2.5 0 1 0 5.0 0a2.5 2.5 0 1 0 -5.0 0',
  ),

  /// Something covered, such as a card's number (CC22).
  eyeOff(
    'M3 12c2.500-4.500 5.500-6.500 9-6.500s6.500 2 9 6.500c-2.500 4.500-5.500 6.500-9 6.500S5.500 16.500 3 12z M9.5 12.0a2.5 2.5 0 1 0 5.0 0a2.5 2.5 0 1 0 -5.0 0M4 4l16 16',
  ),
  cloud('M7 18.500h10a4 4 0 0 0 .8-7.920 6 6 0 0 0-11.550-1.330A4.700 4.700 0 0 0 7 18.500z'),

  /// Corners around a face, as the phones draw Face ID.
  face(
    'M4 8.5V6a2 2 0 0 1 2-2h2.5M15.5 4H18a2 2 0 0 1 2 2v2.5M20 15.5V18a2 2 0 0 1-2 2h-2.5M8.5 20H6a2 2 0 0 1-2-2v-2.5'
    'M9 9.5v1M15 9.5v1M12.5 9.5v3.500h-1M9.2 16a4 4 0 0 0 5.6 0',
  ),
  lock(
    'M8 10.500V8a4 4 0 0 1 8 0v2.500 M7.0 10.5h10.0a2.0 2.0 0 0 1 2.0 2.0v5.5a2.0 2.0 0 0 1 -2.0 2.0h-10.0a2.0 2.0 0 0 1 -2.0 -2.0v-5.5a2.0 2.0 0 0 1 2.0 -2.0z',
  ),
  download('M12 4v11M8 11l4 4 4-4M5 20h14'),
  swipe('M7 7h12l-3-3M17 17H5l3 3'),
  minus('M5 12h14'),
  erase('M9 6h11v12H9l-5-6zM12 9.5l5 5M17 9.5l-5 5'),
  trash('M5 7h14M9.500 7V4.500h5V7M7 7l1 13h8l1-13'),
  tag('M4 4h8l8 8-8 8-8-8zM8 8h.01'),
  work('M4 9h16v10H4zM9 9V6h6v3M4 13.5h16'),
  pin('M12 20.500c4-4.500 6-7.500 6-10.500a6 6 0 1 0-12 0c0 3 2 6 6 10.500zM12 10h.01'),
  split(
    'M3 6a3 3 0 1 0 6 0a3 3 0 1 0-6 0M3 18a3 3 0 1 0 6 0a3 3 0 1 0-6 0M20 4L8.100 15.900M14.500 14.500L20 20M8.100 8.100L12 12',
  ),
  link('M9.500 14.500l5-5M11 7l1.500-1.500a4 4 0 0 1 6 6L17 13M13 17l-1.500 1.500a4 4 0 0 1-6-6L7 11'),
  rises('M12 19V6M6.500 11.500L12 6l5.500 5.500'),
  falls('M12 5v13M6.500 12.500L12 18l5.500-5.500'),
  same('M6 9.500h12M6 14.500h12'),
  help(
    'M9.7 9.7a2.4 2.4 0 1 1 3.4 2.3c-.8.4-1.1.9-1.1 1.7M12 16.6h.01'
    'M3.5 12a8.5 8.5 0 1 0 17 0a8.5 8.5 0 1 0-17 0',
  );

  const AppIcon(this.drawing);

  final String drawing;
}

class LineIcon extends StatelessWidget {
  const LineIcon(this.icon, {super.key, required this.size, required this.color, this.thickness = 1.8});

  final AppIcon icon;
  final double size;
  final Color color;
  final double thickness;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _IconPainter(this));
}

class _IconPainter extends CustomPainter {
  _IconPainter(this.icon);

  final LineIcon icon;

  static final _paths = <AppIcon, Path>{};

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    canvas.drawPath(
      _paths[icon.icon] ??= pathFromSvg(icon.icon.drawing),
      Paint()
        ..style = PaintingStyle.stroke
        ..color = icon.color
        ..strokeWidth = icon.thickness
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_IconPainter old) =>
      old.icon.icon != icon.icon || old.icon.color != icon.color || old.icon.thickness != icon.thickness;
}
