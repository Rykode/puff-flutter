/// What a press does: down, back past its size, and a ripple from the pointer.
library;

import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'curves.dart';
import 'ease.dart';
import 'motion.dart';

abstract final class PuffPressTiming {
  static double pressScale(double width) => width > 260 ? 0.985 : (width > 90 ? 0.955 : 0.88);
  static const press = 0.14;
  static final pressEase = GsapEase('power2.out');
  static const release = 0.8;
  static final releaseEase = GsapEase('elastic.out(1.15, 0.32)');
  static const pulseFrom = 0.92;
  static const pulse = 0.7;
  static const ripple = 0.6;
  static final rippleEase = GsapEase('power2.out');
  static const rippleAlpha = 0.18;
  static const rippleMinWidth = 18.0;
  static const rippleMinHeight = 14.0;
}

double puffRippleDiameter(Size size) => math.sqrt(size.width * size.width + size.height * size.height) * 2;

class PuffNoRipple extends InheritedWidget {
  const PuffNoRipple({super.key, required super.child});

  static bool of(BuildContext context) => context.getInheritedWidgetOfExactType<PuffNoRipple>() != null;

  @override
  bool updateShouldNotify(PuffNoRipple oldWidget) => false;
}

class PuffPressMotion extends StatefulWidget {
  const PuffPressMotion({
    super.key,
    required this.child,
    this.enabled = true,
    this.press = true,
    this.ripple = true,
    this.rippleColor,
    this.borderRadius,
    this.pulse = 0,
  });

  final Widget child;
  final bool enabled;
  final bool press;
  final bool ripple;
  final Color? rippleColor;
  final BorderRadius? borderRadius;
  final int pulse;

  @override
  State<PuffPressMotion> createState() => PuffPressMotionState();
}

class _Ripple {
  _Ripple(this.center, this.diameter, this.controller);

  final Offset center;
  final double diameter;
  final AnimationController controller;
}

class PuffPressMotionState extends State<PuffPressMotion> with TickerProviderStateMixin {
  static int? _claimedPointer;

  AnimationController? _scale;
  double _from = 1;
  double _to = 1;
  Curve _curve = Curves.linear;
  bool _held = false;
  Offset _downAt = Offset.zero;
  final List<_Ripple> _ripples = [];
  PuffMotionData _motion = const PuffMotionData();

  double get scale {
    final controller = _scale;
    if (controller == null) {
      return 1;
    }
    if (controller.isCompleted) {
      return _to;
    }
    return _from + (_to - _from) * _curve.transform(controller.value);
  }

  int get rippleCount => _ripples.length;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motion = PuffMotion.of(context);
  }

  @override
  void didUpdateWidget(PuffPressMotion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.pulse != oldWidget.pulse && widget.enabled && widget.press && _motion.pressOn) {
      _tween(1, PuffPressTiming.pulse, PuffEase.elastic, from: PuffPressTiming.pulseFrom);
    }
  }

  @override
  void dispose() {
    _scale?.dispose();
    final ripples = _ripples.toList();
    _ripples.clear();
    for (final ripple in ripples) {
      ripple.controller.dispose();
    }
    super.dispose();
  }

  void _tween(double to, double seconds, Curve curve, {double? from}) {
    final start = from ?? scale;
    final controller = _scale ??= AnimationController(vsync: this)..addListener(_onScale);
    _from = start;
    _to = to;
    _curve = curve;
    controller.duration = _motion.gsap(seconds);
    controller.forward(from: 0);
  }

  void _onScale() => setState(() {});

  void _onDown(PointerDownEvent event) {
    if (_claimedPointer == event.pointer) {
      return;
    }
    _claimedPointer = event.pointer;
    _downAt = event.position;
    if (!widget.enabled || (event.buttons & kPrimaryButton) == 0 || _motion.off) {
      return;
    }
    if (widget.press && _motion.prefs.press) {
      _held = true;
      _tween(PuffPressTiming.pressScale(context.size?.width ?? 0), PuffPressTiming.press, PuffPressTiming.pressEase);
    }
    if (widget.ripple && _motion.rippleOn && !PuffNoRipple.of(context)) {
      _addRipple(event.localPosition);
    }
  }

  /// A finger that moves off is scrolling, not pressing: the ripple goes too.
  void _onMove(PointerMoveEvent event) {
    if (event.kind == PointerDeviceKind.touch && (event.position - _downAt).distance > kTouchSlop) {
      _onUp(event);
      _dropRipples();
    }
  }

  void _dropRipples() {
    if (_ripples.isEmpty) {
      return;
    }
    final ripples = _ripples.toList();
    setState(_ripples.clear);
    for (final ripple in ripples) {
      ripple.controller.dispose();
    }
  }

  void _onUp(PointerEvent event) {
    // What was pressed can be gone before the pointer comes up, as when it was dragged away.
    if (!_held || !mounted) {
      return;
    }
    _held = false;
    _tween(1, PuffPressTiming.release, PuffPressTiming.releaseEase);
  }

  void _addRipple(Offset position) {
    final size = context.size;
    if (size == null || size.width < PuffPressTiming.rippleMinWidth || size.height < PuffPressTiming.rippleMinHeight) {
      return;
    }
    final controller = AnimationController(vsync: this, duration: _motion.gsap(PuffPressTiming.ripple));
    final ripple = _Ripple(position, puffRippleDiameter(size), controller);
    setState(() => _ripples.add(ripple));
    controller.forward().whenCompleteOrCancel(() {
      if (!_ripples.remove(ripple)) {
        return;
      }
      controller.dispose();
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.rippleColor ?? DefaultTextStyle.of(context).style.color ?? const Color(0xFF808080);
    return _PressScale(
      scale: scale,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _onDown,
        onPointerMove: _onMove,
        onPointerUp: _onUp,
        onPointerCancel: _onUp,
        child: CustomPaint(
          foregroundPainter: _ripples.isEmpty
              ? null
              : _RipplePainter(ripples: _ripples.toList(), color: color, borderRadius: widget.borderRadius ?? BorderRadius.zero),
          child: widget.child,
        ),
      ),
    );
  }
}

class _PressScale extends SingleChildRenderObjectWidget {
  const _PressScale({required this.scale, super.child});

  final double scale;

  Matrix4 get _matrix => Matrix4.diagonal3Values(scale, scale, 1);

  @override
  RenderTransform createRenderObject(BuildContext context) =>
      RenderTransform(transform: _matrix, alignment: Alignment.center, textDirection: Directionality.maybeOf(context));

  @override
  void updateRenderObject(BuildContext context, RenderTransform renderObject) {
    renderObject
      ..transform = _matrix
      ..textDirection = Directionality.maybeOf(context);
  }
}

class _RipplePainter extends CustomPainter {
  _RipplePainter({required this.ripples, required this.color, required this.borderRadius})
    : super(repaint: Listenable.merge([for (final ripple in ripples) ripple.controller]));

  final List<_Ripple> ripples;
  final Color color;
  final BorderRadius borderRadius;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRRect(borderRadius.toRRect(Offset.zero & size));
    for (final ripple in ripples) {
      final t = PuffPressTiming.rippleEase.transform(ripple.controller.value.clamp(0.0, 1.0));
      final alpha = color.a * PuffPressTiming.rippleAlpha * (1 - t);
      if (alpha <= 0) {
        continue;
      }
      canvas.drawCircle(ripple.center, ripple.diameter / 2 * t, Paint()..color = color.withValues(alpha: alpha));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RipplePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.borderRadius != borderRadius || oldDelegate.ripples.length != ripples.length;
}

abstract final class PuffSpinTiming {
  static const duration = 0.9;
  static const rotation = 180.0;
  static const fromScale = 0.6;
}

class PuffSpin extends StatefulWidget {
  const PuffSpin({super.key, required this.child, this.trigger});

  final Widget child;
  final Object? trigger;

  @override
  State<PuffSpin> createState() => PuffSpinState();
}

class PuffSpinState extends State<PuffSpin> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this);

  @override
  void didUpdateWidget(PuffSpin oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.trigger != oldWidget.trigger) {
      spin();
    }
  }

  void spin() {
    final motion = PuffMotion.of(context);
    if (motion.off) {
      return;
    }
    _controller.duration = motion.gsap(PuffSpinTiming.duration);
    _controller.forward(from: 0).whenCompleteOrCancel(() {
      if (mounted) {
        _controller.value = 0;
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final matrix = Matrix4.identity();
        if (_controller.isAnimating) {
          final t = PuffEase.elastic.transform(_controller.value);
          final scale = PuffSpinTiming.fromScale + (1 - PuffSpinTiming.fromScale) * t;
          matrix
            ..rotateZ(PuffSpinTiming.rotation * t * math.pi / 180)
            ..scaleByDouble(scale, scale, 1, 1);
        }
        return Transform(alignment: Alignment.center, transform: matrix, child: child);
      },
    );
  }
}

/// An icon growing under the pointer and giving under a press.
class PuffIconScale extends StatelessWidget {
  const PuffIconScale({super.key, required this.hovered, required this.pressed, required this.child});

  final bool hovered;
  final bool pressed;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedScale(
    scale: pressed
        ? PuffIconMotion.pressScale
        : hovered
        ? PuffIconMotion.hoverScale
        : 1,
    duration: PuffMotion.of(context).css(pressed ? PuffDurations.iconPress : PuffDurations.iconTransform),
    curve: PuffCurves.spring,
    child: child,
  );
}
