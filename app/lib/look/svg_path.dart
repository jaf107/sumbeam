import 'dart:ui';

final _step = RegExp('([MmLlHhVvCcSsAaZz])([^MmLlHhVvCcSsAaZz]*)');
final _number = RegExp(r'-?(\d+\.?\d*|\.\d+)');

/// Turns the drawing steps of an SVG file into a Flutter path. A small letter means "from where the pen is now".
Path pathFromSvg(String drawing) {
  final path = Path();
  var pen = Offset.zero;
  var start = Offset.zero;
  var lastBend = Offset.zero;

  for (final step in _step.allMatches(drawing)) {
    final letter = step[1]!;
    final numbers = [for (final n in _number.allMatches(step[2]!)) double.parse(n[0]!)];
    final from = letter == letter.toLowerCase() ? () => pen : () => Offset.zero;
    Offset point(int i) => Offset(numbers[i], numbers[i + 1]) + from();

    switch (letter.toLowerCase()) {
      case 'm':
        pen = start = point(0);
        path.moveTo(pen.dx, pen.dy);
        // More points after the first one are lines.
        for (var i = 2; i < numbers.length; i += 2) {
          pen = point(i);
          path.lineTo(pen.dx, pen.dy);
        }
      case 'l':
        for (var i = 0; i < numbers.length; i += 2) {
          pen = point(i);
          path.lineTo(pen.dx, pen.dy);
        }
      case 'h':
        for (final x in numbers) {
          pen = Offset(x + from().dx, pen.dy);
          path.lineTo(pen.dx, pen.dy);
        }
      case 'v':
        for (final y in numbers) {
          pen = Offset(pen.dx, y + from().dy);
          path.lineTo(pen.dx, pen.dy);
        }
      case 'c':
        for (var i = 0; i < numbers.length; i += 6) {
          final bend = point(i);
          lastBend = point(i + 2);
          pen = point(i + 4);
          path.cubicTo(bend.dx, bend.dy, lastBend.dx, lastBend.dy, pen.dx, pen.dy);
        }
      case 's':
        for (var i = 0; i < numbers.length; i += 4) {
          final bend = pen * 2 - lastBend;
          lastBend = point(i);
          pen = point(i + 2);
          path.cubicTo(bend.dx, bend.dy, lastBend.dx, lastBend.dy, pen.dx, pen.dy);
        }
      case 'a':
        for (var i = 0; i < numbers.length; i += 7) {
          pen = point(i + 5);
          path.arcToPoint(
            pen,
            radius: Radius.elliptical(numbers[i], numbers[i + 1]),
            rotation: numbers[i + 2],
            largeArc: numbers[i + 3] == 1,
            clockwise: numbers[i + 4] == 1,
          );
        }
      case 'z':
        pen = start;
        path.close();
    }
    if (!'cs'.contains(letter.toLowerCase())) lastBend = pen;
  }
  return path;
}
