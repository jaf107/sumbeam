import 'package:flutter/widgets.dart';

import 'svg_path.dart';

/// The real icons of the services Sumbeam connects to, as those services publish them:
/// fonts.gstatic.com/s/i/productlogos, "googleg" and "gmail_2020q4". Google doesn't allow other colours or shapes.
enum ServiceLogo {
  google(24, [
    (
      Color(0xff4285f4),
      'M22.56 12.25c0-.78-.07-1.53-.2-2.25H12v4.26h5.92c-.26 1.37-1.04 2.53-2.21 3.31v2.77h3.57c2.08-1.92 3.28-4.74 3.28-8.09z',
    ),
    (
      Color(0xff34a853),
      'M12 23c2.97 0 5.46-.98 7.28-2.66l-3.57-2.77c-.98.66-2.23 1.06-3.71 1.06-2.86 0-5.29-1.93-6.16-4.53H2.18v2.84C3.99 20.53 7.7 23 12 23z',
    ),
    (
      Color(0xfffbbc05),
      'M5.84 14.09c-.22-.66-.35-1.36-.35-2.09s.13-1.43.35-2.09V7.07H2.18C1.43 8.55 1 10.22 1 12s.43 3.45 1.18 4.93l2.85-2.22.81-.62z',
    ),
    (
      Color(0xffea4335),
      'M12 5.38c1.62 0 3.06.56 4.21 1.64l3.15-3.15C17.45 2.09 14.97 1 12 1 7.7 1 3.99 3.47 2.18 7.07l3.66 2.84c.87-2.6 3.3-4.53 6.16-4.53z',
    ),
  ]),
  gmail(192, [
    (Color(0xffc5221f), 'M8,46v16l18.35,17.76L48,92l4-26.93L48,40l-11.2-8.4C24.93,22.7,8,31.17,8,46'),
    (Color(0xfffbbc04), 'M144,40l-4,25.4l4,26.6l19.65-9.73L184,62V46c0-14.83-16.93-23.3-28.8-14.4L144,40z'),
    (Color(0xff4285f4), 'M20,160h28V92L8,62v86C8,154.63,13.37,160,20,160'),
    (Color(0xff34a853), 'M144,160h28c6.63,0,12-5.37,12-12V62l-40,30V160z'),
    (Color(0xffea4335), 'M96,76L48,40V92L96,128L144,92V40z'),
  ]);

  const ServiceLogo(this.side, this.shapes);

  /// The square the shapes are drawn on.
  final double side;

  /// Drawing steps, as in an SVG file, each with its colour.
  final List<(Color, String)> shapes;
}

class ServiceIcon extends StatelessWidget {
  const ServiceIcon(this.logo, {super.key, required this.size});

  final ServiceLogo logo;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _LogoPainter(logo));
}

class _LogoPainter extends CustomPainter {
  _LogoPainter(this.logo);

  final ServiceLogo logo;

  static final _paths = <ServiceLogo, List<Path>>{};

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / logo.side);
    final paths = _paths[logo] ??= [for (final (_, drawing) in logo.shapes) pathFromSvg(drawing)];
    for (final (i, (color, _)) in logo.shapes.indexed) {
      canvas.drawPath(paths[i], Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_LogoPainter old) => old.logo != logo;
}
