import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'motion.dart';

/// Where an icon is while its signature animation plays. Offsets are fractions
/// of the icon's size, the rotation is in radians, everything pivots on the
/// icon's centre.
@immutable
class PuffIconPose {
  const PuffIconPose({this.dx = 0, this.dy = 0, this.rotation = 0, this.scaleX = 1, this.scaleY = 1});

  static const rest = PuffIconPose();

  final double dx;
  final double dy;
  final double rotation;
  final double scaleX;
  final double scaleY;

  bool get isRest => dx == 0 && dy == 0 && rotation == 0 && scaleX == 1 && scaleY == 1;
}

/// The one short animation each icon plays when it is hovered, or when its
/// owner asks for a replay. [duration] is the length at normal speed.
enum PuffIconAnimation {
  none(Duration.zero),
  pop(Duration(milliseconds: 360)),
  beat(Duration(milliseconds: 520)),
  spin(Duration(milliseconds: 620)),
  turnQuarter(Duration(milliseconds: 420)),
  turnEighth(Duration(milliseconds: 420)),
  ring(Duration(milliseconds: 620)),
  wiggle(Duration(milliseconds: 480)),
  hop(Duration(milliseconds: 420)),
  blink(Duration(milliseconds: 380)),
  tilt(Duration(milliseconds: 420)),
  nudgeUp(Duration(milliseconds: 380)),
  nudgeDown(Duration(milliseconds: 380)),
  nudgeLeft(Duration(milliseconds: 380)),
  nudgeRight(Duration(milliseconds: 380)),
  launch(Duration(milliseconds: 520)),
  rise(Duration(milliseconds: 900));

  const PuffIconAnimation(this.duration);

  final Duration duration;

  /// [t] runs 0 to 1. Every motion starts and ends at rest.
  PuffIconPose pose(double t) {
    final wave = math.sin(t * math.pi);
    final decay = math.pow(1 - t, 1.6).toDouble();
    switch (this) {
      case PuffIconAnimation.none:
        return PuffIconPose.rest;
      case PuffIconAnimation.pop:
        final s = 1 + 0.22 * wave;
        return PuffIconPose(scaleX: s, scaleY: s);
      case PuffIconAnimation.beat:
        final s = 1 + 0.18 * math.sin(t * math.pi * 2).abs() * (1 - t * 0.4);
        return PuffIconPose(scaleX: s, scaleY: s);
      case PuffIconAnimation.spin:
        return PuffIconPose(rotation: Curves.easeInOutCubic.transform(t) * math.pi * 2);
      case PuffIconAnimation.turnQuarter:
        return PuffIconPose(rotation: Curves.easeInOutCubic.transform(t) * math.pi / 2);
      case PuffIconAnimation.turnEighth:
        return PuffIconPose(rotation: Curves.easeInOutCubic.transform(t) * math.pi / 4);
      case PuffIconAnimation.ring:
        return PuffIconPose(rotation: math.sin(t * math.pi * 5) * 0.34 * decay);
      case PuffIconAnimation.wiggle:
        return PuffIconPose(rotation: math.sin(t * math.pi * 4) * 0.2 * decay, dx: math.sin(t * math.pi * 4) * 0.04 * decay);
      case PuffIconAnimation.hop:
        return PuffIconPose(dy: -0.18 * wave);
      case PuffIconAnimation.blink:
        return PuffIconPose(scaleY: 1 - 0.8 * math.pow(wave, 2).toDouble());
      case PuffIconAnimation.tilt:
        return PuffIconPose(rotation: -0.5 * wave);
      case PuffIconAnimation.nudgeUp:
        return PuffIconPose(dy: -0.2 * wave);
      case PuffIconAnimation.nudgeDown:
        return PuffIconPose(dy: 0.2 * wave);
      case PuffIconAnimation.nudgeLeft:
        return PuffIconPose(dx: -0.2 * wave);
      case PuffIconAnimation.nudgeRight:
        return PuffIconPose(dx: 0.2 * wave);
      case PuffIconAnimation.launch:
        final out = Curves.easeIn.transform(t);
        // fly off towards the top right and drop back in from the bottom left
        if (t < 0.5) {
          final k = out * 2;
          return PuffIconPose(dx: 0.7 * k, dy: -0.7 * k);
        }
        final k = (1 - t) * 2;
        return PuffIconPose(dx: -0.7 * k, dy: 0.7 * k);
      case PuffIconAnimation.rise:
        // a slow, soft lift towards the top right that settles back where it began,
        // always inside the icon's own box
        final lift = Curves.easeInOutSine.transform(t < 0.5 ? t * 2 : 2 - t * 2);
        return PuffIconPose(dx: 0.1 * lift, dy: -0.1 * lift);
    }
  }
}

/// Wrap a button, card or row in this to play the signature motion of every
/// [PuffPlayingIcon] inside it while the pointer is over the whole thing, not only over
/// the icon itself.
class PuffIconPlay extends StatefulWidget {
  const PuffIconPlay({super.key, this.enabled = true, this.over, required this.child});

  /// A disabled button keeps its icons still.
  final bool enabled;

  /// Given by an owner that already knows it. Null watches the pointer here.
  final bool? over;

  final Widget child;

  static bool hovering(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_Hover>()?.hovering ?? false;

  @override
  State<PuffIconPlay> createState() => _PuffIconPlayState();
}

class _PuffIconPlayState extends State<PuffIconPlay> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final scope = _Hover(hovering: (widget.over ?? _hovering) && widget.enabled, child: widget.child);
    if (widget.over != null) {
      return scope;
    }
    return MouseRegion(
      hitTestBehavior: HitTestBehavior.translucent,
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: scope,
    );
  }
}

class _Hover extends InheritedWidget {
  const _Hover({required this.hovering, required super.child});

  final bool hovering;

  @override
  bool updateShouldNotify(_Hover oldWidget) => oldWidget.hovering != hovering;
}

/// Plays [motion] on [child], an icon, as the pointer comes onto it or onto the
/// [PuffIconPlay] round it, and ends at rest.
class PuffPlayingIcon extends StatefulWidget {
  const PuffPlayingIcon({super.key, this.motion = PuffIconAnimation.pop, this.replay, required this.child});

  final PuffIconAnimation motion;

  /// Plays again whenever this changes.
  final Object? replay;

  final Widget child;

  @override
  State<PuffPlayingIcon> createState() => _PuffPlayingIconState();
}

class _PuffPlayingIconState extends State<PuffPlayingIcon> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this);
  bool _hovering = false;
  bool _scopeHovering = false;

  void _play() {
    final motion = PuffMotion.of(context);
    if (widget.motion == PuffIconAnimation.none || motion.off) {
      return;
    }
    _controller.duration = Duration(microseconds: (widget.motion.duration.inMicroseconds / motion.speed).round());
    _controller.forward(from: 0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final now = PuffIconPlay.hovering(context);
    if (now && !_scopeHovering) {
      _play();
    }
    _scopeHovering = now;
  }

  @override
  void didUpdateWidget(PuffPlayingIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.replay != oldWidget.replay) {
      _play();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    hitTestBehavior: HitTestBehavior.translucent,
    onEnter: (_) {
      if (!_hovering) {
        _hovering = true;
        if (!_scopeHovering) {
          _play();
        }
      }
    },
    onExit: (_) => _hovering = false,
    child: _IconPoseView(motion: widget.motion, animation: _controller, child: widget.child),
  );
}

class _IconPoseView extends AnimatedWidget {
  const _IconPoseView({required this.motion, required Animation<double> animation, required this.child}) : super(listenable: animation);

  final PuffIconAnimation motion;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = (listenable as Animation<double>).value;
    final pose = t > 0 && t < 1 ? motion.pose(t) : PuffIconPose.rest;
    return FractionalTranslation(
      translation: Offset(pose.dx, pose.dy),
      transformHitTests: false,
      child: Transform(
        alignment: Alignment.center,
        transformHitTests: false,
        transform: Matrix4.identity()
          ..rotateZ(pose.rotation)
          ..scaleByDouble(pose.scaleX, pose.scaleY, 1, 1),
        child: child,
      ),
    );
  }
}
