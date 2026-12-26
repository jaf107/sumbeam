import 'dart:math';
import 'dart:ui';

/// Makes a colour from lightness (0 to 1), strength and hue (0 to 360), a system called OKLCH.
///
/// In this system two colours with the same lightness really look equally light. So a stronger shade
/// always reads as "more", whatever the hue is, and text on top of it stays readable.
Color shade(double lightness, double strength, double hue) {
  // Some combinations don't exist on a screen. Weaken the colour a little at a time until it does.
  while (true) {
    final parts = _redGreenBlue(lightness, max(0, strength), hue);
    final fits = parts.every((part) => part >= -0.0005 && part <= 1.0005);
    if (fits || strength <= 0) {
      final [red, green, blue] = [for (final part in parts) _forScreen(part)];
      return Color.fromARGB(255, red, green, blue);
    }
    strength -= 0.004;
  }
}

// The numbers below are the published OKLab conversion: https://bottosson.github.io/posts/oklab/
List<double> _redGreenBlue(double lightness, double strength, double hue) {
  final a = strength * cos(hue * pi / 180);
  final b = strength * sin(hue * pi / 180);
  final l = pow(lightness + 0.3963377774 * a + 0.2158037573 * b, 3);
  final m = pow(lightness - 0.1055613458 * a - 0.0638541728 * b, 3);
  final s = pow(lightness - 0.0894841775 * a - 1.291485548 * b, 3);
  return [
    4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
    -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
    -0.0041960863 * l - 0.7034186147 * m + 1.707614701 * s,
  ];
}

int _forScreen(double part) {
  final light = part.clamp(0.0, 1.0);
  final value = light <= 0.0031308 ? 12.92 * light : 1.055 * pow(light, 1 / 2.4) - 0.055;
  return (value * 255).round();
}

/// The way back: how much light a part of a colour gives.
double lightOf(double part) => part <= 0.04045 ? part / 12.92 : pow((part + 0.055) / 1.055, 2.4).toDouble();

/// Red, green and blue light as lightness and two colour directions, so that equal steps look equal.
List<double> perceived(List<double> light) {
  final [red, green, blue] = light;
  double root(num value) => pow(value, 1 / 3).toDouble();
  final l = root(0.4122214708 * red + 0.5363325363 * green + 0.0514459929 * blue);
  final m = root(0.2119034982 * red + 0.6806995451 * green + 0.1073969566 * blue);
  final s = root(0.0883024619 * red + 0.2817188376 * green + 0.6299787005 * blue);
  return [
    0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s,
    1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s,
    0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s,
  ];
}
