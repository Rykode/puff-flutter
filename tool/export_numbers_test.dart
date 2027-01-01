/// Writes the numbers of this package as JSON, for its siblings in other languages to test against:
///
///     PUFF_NUMBERS=../PuffKotlin/puff/src/test/resources/puff-numbers.json flutter test tool/export_numbers_test.dart
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puff/puff.dart';

double _round(double v) => double.parse(v.toStringAsFixed(6));

List<double> _pose(PuffPose p) =>
    [p.opacity, p.x, p.y, p.xPercent, p.yPercent, p.scale, p.scaleX, p.scaleY, p.rotation, p.blur, p.clipBottom].map(_round).toList();

final _steps = [for (var i = 0; i <= 20; i++) i / 20];

class _Clock extends ChangeNotifier implements PuffPresenceClock {
  _Clock(this.time, {this.exiting = false, this.enteredAt = 0});

  @override
  final double time;
  @override
  final bool exiting;
  @override
  final double enteredAt;
}

Map<String, Object?> _layer(PuffPresenceLayer layer) => {
  'enterEnd': _round(layer.enterEnd),
  'exitEnd': _round(layer.exitEnd),
  'enter': [for (final t in _steps) _pose(layer.poseAt(_Clock(t * layer.enterEnd)))],
  // Once from rest, and once from a third of the way in.
  for (final (name, from) in [('exit', layer.enterEnd), ('cutShort', layer.enterEnd / 3)])
    name: [for (final t in _steps) _pose(layer.poseAt(_Clock(t * layer.exitEnd, exiting: true, enteredAt: from)))],
};

Map<String, Object?> _cascade(PuffCascade cascade) => {
  'maxEnd': _round(cascade.maxEnd),
  for (final count in [1, 5, 40])
    '$count': [
      for (final index in [0, 2, 4, 17, 30])
        if (index < count)
          {
            'index': index,
            'start': _round(cascade.startOf(index, count)),
            'poses': [for (final t in _steps) _pose(cascade.poseAt(index, count, t * cascade.maxEnd))],
          },
    ],
};

void main() {
  final path = Platform.environment['PUFF_NUMBERS'];

  test('writes the numbers', () {
    final curves = <String, Curve>{
      for (final name in [
        'none', 'sine.in', 'sine.out', 'sine.inOut', 'circ.in', 'circ.out', 'circ.inOut', 'expo.in', 'expo.out', 'expo.inOut', //
        for (var p = 1; p <= 4; p++) ...['power$p.in', 'power$p.out', 'power$p.inOut'],
        'back.in', 'back.out', 'back.inOut', 'back.out(1.5)', 'back.out(1.8)', 'back.out(2.6)', //
        'elastic.in', 'elastic.out', 'elastic.inOut', 'elastic.out(1.1, 0.4)', 'elastic.out(1.15, 0.32)', 'elastic.out(0.7, 0.3)',
      ])
        name: GsapEase(name),
      'css.spring': PuffCurves.spring,
      'css.outExpo': PuffCurves.outExpo,
      'css.easeIn': PuffCurves.easeIn,
      'css.easeOut': PuffCurves.easeOut,
      'css.easeInOut': PuffCurves.easeInOut,
      'css.spin': PuffCurves.spin,
      'css.drag': PuffDragFeel.curve,
    };
    final specs = {
      'modal': PuffPresenceSpecs.modal,
      'popover': PuffPresenceSpecs.popover,
      'popoverUp': PuffPresenceSpecs.popoverUp,
      'tooltip': PuffPresenceSpecs.tooltip,
      'panel': PuffPresenceSpecs.panel,
      'backdrop': PuffPresenceSpecs.backdrop,
      'toast': PuffPresenceSpecs.toast,
    };
    final numbers = {
      'curves': {
        for (final MapEntry(:key, :value) in curves.entries) key: [for (final t in _steps) _round(value.transform(t))],
      },
      'presence': {
        for (final MapEntry(:key, :value) in specs.entries)
          key: {
            'enterLength': _round(value.enterLength),
            'exitLength': _round(value.exitLength),
            'layer': _layer(value.layer),
            'inner': _layer(value.inner),
            if (value.cascade case final cascade?) 'cascade': _cascade(cascade),
          },
      },
      'cascades': {
        'sidebarLabels': _cascade(PuffPresenceSpecs.sidebarLabels),
        'disclosureItems': _cascade(PuffPresenceSpecs.disclosureItems),
      },
      'icons': {
        for (final icon in PuffIconAnimation.values)
          if (icon != PuffIconAnimation.none)
            icon.name: {
              'seconds': icon.duration.inMilliseconds / 1000,
              'poses': [
                for (final t in _steps)
                  () {
                    final p = icon.pose(t);
                    return [p.dx, p.dy, p.rotation, p.scaleX, p.scaleY].map(_round).toList();
                  }(),
              ],
            },
      },
      'reveal': [
        for (final kind in PuffRevealKind.values)
          for (final entrance in [PuffViewEntrance.fade, PuffViewEntrance.slide, PuffViewEntrance.scale])
            for (final fromScroll in [false, true])
              for (final blur in [false, true])
                () {
                  final spec = puffRevealSpec(kind: kind, entrance: entrance, fromScroll: fromScroll, blur: blur);
                  return {
                    'kind': kind.name,
                    'entrance': entrance.name,
                    'fromScroll': fromScroll,
                    'blur': blur,
                    'from': _pose(spec.from),
                    'seconds': spec.duration,
                    'ease': [for (final t in _steps) _round(spec.ease.transform(t))],
                  };
                }(),
      ],
      'revealDelay': [for (var i = 0; i < 40; i++) _round(puffRevealDelay(i, base: puffRevealViewDelay))],
      'scrollDelay': [for (var i = 0; i < 40; i++) _round(puffScrollRevealDelay(i))],
      'press': {
        for (final width in [10, 90, 91, 260, 261, 900]) '$width': PuffPressTiming.pressScale(width.toDouble()),
        'down': PuffPressTiming.press,
        'release': PuffPressTiming.release,
        'ripple': PuffPressTiming.ripple,
        'rippleAlpha': PuffPressTiming.rippleAlpha,
        'pressEase': [for (final t in _steps) _round(PuffPressTiming.pressEase.transform(t))],
        'releaseEase': [for (final t in _steps) _round(PuffPressTiming.releaseEase.transform(t))],
        'rippleEase': [for (final t in _steps) _round(PuffPressTiming.rippleEase.transform(t))],
      },
      'motion': [
        for (final intensity in PuffMotionIntensity.values)
          for (final speed in [0.5, 1.0, 1.5, 2.5])
            for (final reduced in [false, true])
              () {
                final motion = PuffMotionData(
                  prefs: PuffMotionPrefs(intensity: intensity, speed: speed),
                  osReduced: reduced,
                );
                return {
                  'intensity': intensity.name,
                  'speed': speed,
                  'reduced': reduced,
                  'off': motion.off,
                  'press': motion.pressOn,
                  'ripple': motion.rippleOn,
                  'entrance': motion.entranceOn,
                  'gsap': motion.gsap(0.3).inMicroseconds / 1000,
                  'css': motion.css(const Duration(milliseconds: 300)).inMicroseconds / 1000,
                };
              }(),
      ],
      'limits': {
        'maxBatch': puffRevealMaxBatch,
        'blurLimit': puffRevealBlurLimit,
        'paneFade': puffRevealPaneFade,
        'viewDelay': puffRevealViewDelay,
        'rippleDiameter': puffRippleDiameter(const Size(30, 40)),
        'rippleMinWidth': PuffPressTiming.rippleMinWidth,
        'rippleMinHeight': PuffPressTiming.rippleMinHeight,
        'liftScale': PuffDragFeel.liftScale,
        'lift': PuffDragFeel.liftDuration.inMilliseconds / 1000,
        'drop': PuffDragFeel.drop.duration.inMilliseconds / 1000,
        'reflow': PuffDragFeel.reflow.duration.inMilliseconds / 1000,
        'ghost': PuffDragFeel.ghostOpacity,
        'color': PuffDurations.color.inMilliseconds / 1000,
        'interactive': PuffDurations.interactive.inMilliseconds / 1000,
        'progress': PuffDurations.progress.inMilliseconds / 1000,
        'iconTransform': PuffDurations.iconTransform.inMilliseconds / 1000,
        'iconPress': PuffDurations.iconPress.inMilliseconds / 1000,
        'focusPop': PuffDurations.focusPop.inMilliseconds / 1000,
      },
      'disclosure': {'open': PuffDisclosure.openSeconds, 'close': PuffDisclosure.closeSeconds},
    };
    File(path!)
      ..parent.createSync(recursive: true)
      ..writeAsStringSync('${jsonEncode(numbers)}\n');
  }, skip: path == null ? 'PUFF_NUMBERS says where to' : false);
}
