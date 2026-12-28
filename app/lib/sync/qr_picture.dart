import 'package:flutter/widgets.dart';
import 'package:qr/qr.dart';

import '../look/look.dart';

/// A QR code for [text]. Always dark on light, even in a dark theme, because not every camera reads it the other way.
class QrPicture extends StatelessWidget {
  const QrPicture(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final look = Look.of(context);
    final (dark, light) = look.isDark ? (look.page, look.ink) : (look.ink, look.card);
    return Semantics(
      label: 'QR code',
      child: Center(
        child: Container(
          width: 240,
          height: 240,
          padding: const EdgeInsets.all(16), // the quiet edge a camera needs
          decoration: look.box(light),
          child: CustomPaint(
            painter: _Squares(
              QrImage(QrCode(payload: QrPayload.fromString(text), errorCorrectLevel: QrErrorCorrectLevel.medium)),
              dark,
            ),
          ),
        ),
      ),
    );
  }
}

class _Squares extends CustomPainter {
  _Squares(this.image, this.color);

  final QrImage image;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final count = image.moduleCount;
    final side = size.shortestSide / count;
    final paint = Paint()..color = color;
    for (var x = 0; x < count; x++) {
      for (var y = 0; y < count; y++) {
        // A little bigger than the square, so no thin lines show between neighbours.
        if (image.isDark(y, x)) canvas.drawRect(Rect.fromLTWH(x * side, y * side, side + 0.5, side + 0.5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Squares old) => old.image != image || old.color != color;
}
