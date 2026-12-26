import 'dart:math';
import 'dart:ui';

import 'shades.dart';

/// How well two colours can be told apart, for people who see all colours and for the two common kinds of
/// colour blindness.
enum Difference { same, hardForSome, clear }

Difference differenceBetween(Color a, Color b) {
  final (everyone, colourBlind) = _distances(a, b);
  if (everyone < 12) return Difference.same;
  return colourBlind < 8 ? Difference.hardForSome : Difference.clear;
}

/// The larger, the easier to tell apart for everyone.
double distanceForAll(Color a, Color b) {
  final (everyone, colourBlind) = _distances(a, b);
  return min(everyone, colourBlind);
}

(double, double) _distances(Color a, Color b) {
  final [everyone, ...colourBlind] = [for (final eyes in _eyes) _distance(_seen(a, eyes), _seen(b, eyes))];
  return (everyone, colourBlind.reduce(min));
}

double _distance(List<double> a, List<double> b) =>
    100 * sqrt([for (var i = 0; i < 3; i++) pow(a[i] - b[i], 2)].fold(0.0, (sum, part) => sum + part));

List<double> _seen(Color color, List<List<double>> eyes) {
  final light = [lightOf(color.r), lightOf(color.g), lightOf(color.b)];
  return perceived([for (final row in eyes) max(0, row[0] * light[0] + row[1] * light[1] + row[2] * light[2])]);
}

/// How each kind of eye mixes red, green and blue light. The numbers for the last two, protanopia and
/// deuteranopia, are published by Machado, Oliveira and Fernandes (2009).
const _eyes = [
  [
    [1.0, 0.0, 0.0],
    [0.0, 1.0, 0.0],
    [0.0, 0.0, 1.0],
  ],
  [
    [0.152286, 1.052583, -0.204868],
    [0.114503, 0.786281, 0.099216],
    [-0.003882, -0.048116, 1.051998],
  ],
  [
    [0.367322, 0.860646, -0.227968],
    [0.280085, 0.672501, 0.047413],
    [-0.01182, 0.04294, 0.968881],
  ],
];
