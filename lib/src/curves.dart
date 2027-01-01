/// Curves and lengths for state changes: colour, border, size, icons.
library;

import 'package:flutter/animation.dart';

abstract final class PuffCurves {
  static const spring = Cubic(0.34, 1.56, 0.64, 1);
  static const outExpo = Cubic(0.16, 1, 0.3, 1);
  static const easeIn = Cubic(0.4, 0, 1, 1);
  static const easeOut = Cubic(0, 0, 0.2, 1);
  static const easeInOut = Cubic(0.4, 0, 0.2, 1);
  static const spin = Cubic(0.55, 0.15, 0.45, 0.85);
}

abstract final class PuffDurations {
  static const color = Duration(milliseconds: 260);
  static const interactive = Duration(milliseconds: 280);
  static const progress = Duration(milliseconds: 600);
  static const iconTransform = Duration(milliseconds: 500);
  static const iconPress = Duration(milliseconds: 120);
  static const focusPop = Duration(milliseconds: 450);
  static const themeTransition = Duration(milliseconds: 450);
}

abstract final class PuffIconMotion {
  static const hoverScale = 1.16;
  static const pressScale = 0.86;
}
