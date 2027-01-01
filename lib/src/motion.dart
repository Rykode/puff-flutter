/// The settings at work: how long things take, and whether they move.
library;

import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/widgets.dart';

import 'prefs.dart';

export 'prefs.dart';

@immutable
class PuffMotionData {
  const PuffMotionData({this.prefs = const PuffMotionPrefs(), this.osReduced = false, this.isLinux = false});

  final PuffMotionPrefs prefs;
  final bool osReduced;
  final bool isLinux;

  static const offTimeScale = 40.0;
  static const _cssOff = Duration(microseconds: 10);

  bool get off => osReduced || prefs.intensity == PuffMotionIntensity.none;
  bool get flourishes => !off && prefs.intensity == PuffMotionIntensity.full;
  bool get blur => !isLinux;
  double get speed => (prefs.intensity == PuffMotionIntensity.subtle ? 1.8 : 1) * prefs.speed;
  double get timeScale => off ? offTimeScale : speed;

  bool get entranceOn => !off && prefs.entrance != PuffViewEntrance.none;
  bool get pressOn => !off && prefs.press;
  bool get rippleOn => prefs.ripple && flourishes;
  bool get numbersOn => prefs.animatedNumbers && prefs.intensity != PuffMotionIntensity.none && !osReduced;

  Duration gsap(double seconds) => Duration(microseconds: (seconds * 1e6 / timeScale).round());

  Duration css(Duration base) {
    if (off) {
      return _cssOff;
    }
    return Duration(microseconds: (base.inMicroseconds / (speed <= 0 ? 1 : speed)).round());
  }

  @override
  bool operator ==(Object other) =>
      other is PuffMotionData && other.prefs == prefs && other.osReduced == osReduced && other.isLinux == isLinux;

  @override
  int get hashCode => Object.hash(prefs, osReduced, isLinux);
}

class PuffMotion extends StatelessWidget {
  const PuffMotion({super.key, this.prefs = const PuffMotionPrefs(), this.osReduced, required this.child});

  final PuffMotionPrefs prefs;
  final bool? osReduced;
  final Widget child;

  static PuffMotionData of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_PuffMotionScope>();
    if (scope != null) {
      return scope.data;
    }
    return PuffMotionData(osReduced: MediaQuery.maybeDisableAnimationsOf(context) ?? false, isLinux: _isLinux);
  }

  static bool get _isLinux => defaultTargetPlatform == TargetPlatform.linux;

  @override
  Widget build(BuildContext context) {
    final reduced = osReduced ?? MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return _PuffMotionScope(
      data: PuffMotionData(prefs: prefs, osReduced: reduced, isLinux: _isLinux),
      child: child,
    );
  }
}

class _PuffMotionScope extends InheritedWidget {
  const _PuffMotionScope({required this.data, required super.child});

  final PuffMotionData data;

  @override
  bool updateShouldNotify(_PuffMotionScope oldWidget) => data != oldWidget.data;
}

double puffStaggerAmount(int index, int count, double amount) => count <= 1 ? 0 : index * amount / (count - 1);
