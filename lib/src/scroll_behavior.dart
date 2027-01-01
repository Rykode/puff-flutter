/// The wheel's glide for every view under an app, not only those with a
/// [PuffSmoothScrollController].
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'motion.dart';
import 'smooth_scroll.dart';

/// An app's way of scrolling: a mouse wheel glides every view, not only those
/// with a [PuffSmoothScrollController]. A trackpad and a drag stay direct. All else
/// is as [parent] has it:
///
/// ```dart
/// MaterialApp(
///   scrollBehavior: const PuffScrollBehavior(parent: MaterialScrollBehavior()),
/// )
/// ```
class PuffScrollBehavior extends ScrollBehavior {
  const PuffScrollBehavior({this.parent = const ScrollBehavior(), this.indicator = true});

  final ScrollBehavior parent;

  /// False where a view asked for no overscroll indicator, as a text field
  /// does. It still glides.
  final bool indicator;

  @override
  Widget buildOverscrollIndicator(BuildContext context, Widget child, ScrollableDetails details) =>
      _Wheel(scrollable: context, child: indicator ? parent.buildOverscrollIndicator(context, child, details) : child);

  // Flutter leaves the method above out altogether where there is no
  // indicator, and the wheel goes with it: so the indicator is dropped here
  // instead.
  @override
  ScrollBehavior copyWith({
    bool? scrollbars,
    bool? overscroll,
    Set<PointerDeviceKind>? dragDevices,
    MultitouchDragStrategy? multitouchDragStrategy,
    Set<LogicalKeyboardKey>? pointerAxisModifiers,
    ScrollPhysics? physics,
    TargetPlatform? platform,
    ScrollViewKeyboardDismissBehavior? keyboardDismissBehavior,
  }) => PuffScrollBehavior(
    indicator: overscroll ?? indicator,
    parent: parent.copyWith(
      scrollbars: scrollbars,
      dragDevices: dragDevices,
      multitouchDragStrategy: multitouchDragStrategy,
      pointerAxisModifiers: pointerAxisModifiers,
      physics: physics,
      platform: platform,
      keyboardDismissBehavior: keyboardDismissBehavior,
    ),
  );

  @override
  Widget buildScrollbar(BuildContext context, Widget child, ScrollableDetails details) => parent.buildScrollbar(context, child, details);

  @override
  TargetPlatform getPlatform(BuildContext context) => parent.getPlatform(context);

  @override
  Set<PointerDeviceKind> get dragDevices => parent.dragDevices;

  @override
  MultitouchDragStrategy getMultitouchDragStrategy(BuildContext context) => parent.getMultitouchDragStrategy(context);

  @override
  Set<LogicalKeyboardKey> get pointerAxisModifiers => parent.pointerAxisModifiers;

  @override
  GestureVelocityTrackerBuilder velocityTrackerBuilder(BuildContext context) => parent.velocityTrackerBuilder(context);

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) => parent.getScrollPhysics(context);

  @override
  ScrollViewKeyboardDismissBehavior getKeyboardDismissBehavior(BuildContext context) => parent.getKeyboardDismissBehavior(context);

  @override
  bool shouldNotify(PuffScrollBehavior oldDelegate) =>
      indicator != oldDelegate.indicator || parent.runtimeType != oldDelegate.parent.runtimeType || parent.shouldNotify(oldDelegate.parent);
}

/// Round something that answers the wheel itself, so the views round it leave
/// it the events it [wants].
class PuffOwnWheel extends SingleChildRenderObjectWidget {
  const PuffOwnWheel({super.key, required this.wants, required super.child});

  final bool Function(PointerScrollEvent event) wants;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderOwn(wants);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) => (renderObject as _RenderOwn).wants = wants;
}

/// Who has asked for the wheel, by the path of the hit test they were met on:
/// the one thing every part of a hit test shares.
final _asked = Expando<bool Function(PointerScrollEvent)>();

class _RenderOwn extends RenderProxyBox {
  _RenderOwn(this.wants);
  bool Function(PointerScrollEvent) wants;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final hit = super.hitTest(result, position: position);
    if (hit) _asked[result.path] = wants;
    return hit;
  }
}

class _WheelEntry extends BoxHitTestEntry {
  _WheelEntry(super.target, super.localPosition, this.path);
  final Object path;

  /// Whether anything inside was hit after all.
  var live = false;
}

class _Wheel extends SingleChildRenderObjectWidget {
  const _Wheel({required this.scrollable, required super.child});

  /// The context of the Scrollable round [child].
  final BuildContext scrollable;

  @override
  _RenderWheel createRenderObject(BuildContext context) => _RenderWheel(scrollable);

  @override
  void updateRenderObject(BuildContext context, _RenderWheel render) => render.scrollable = scrollable;
}

/// Puts itself ahead of what it holds among those a wheel event reaches, so
/// it can answer before the Scrollable's own jump does.
class _RenderWheel extends RenderProxyBox {
  _RenderWheel(this.scrollable);
  BuildContext scrollable;

  /// The views under the pointer for the event now being handed out, the
  /// outermost first.
  static final _under = <_RenderWheel>[];

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!size.contains(position)) return false;
    // Added before what is inside, and counted only if that is hit: trying it
    // twice instead would double at every level of nesting.
    final entry = _WheelEntry(this, position, result.path);
    result.add(entry);
    return entry.live = hitTestChildren(result, position: position);
  }

  @override
  void handleEvent(PointerEvent event, BoxHitTestEntry entry) {
    if (entry is! _WheelEntry || !entry.live) return;
    // A press takes hold of the view, as it does in the middle of any glide.
    if (event is PointerDownEvent) {
      if (_position case final position?) _stop(position);
    }
    if (event is! PointerScrollEvent) return;
    // With these held, the wheel means something else: zooming.
    final keys = HardwareKeyboard.instance;
    if (keys.isControlPressed || keys.isMetaPressed) return;
    if (_asked[entry.path]?.call(event) ?? false) {
      return;
    }
    // Where motion is off the Scrollable jumps, as it always did.
    if (!scrollable.mounted || PuffMotion.of(scrollable).off) {
      return;
    }
    if (_under.isEmpty) {
      // The first told asks to answer, for all of them, once all are told.
      GestureBinding.instance.pointerSignalResolver.register(event, _answer);
      scheduleMicrotask(_under.clear);
    }
    _under.add(this);
  }

  ScrollPosition? get _position {
    if (!scrollable.mounted) return null;
    final element = scrollable;
    if (element is! StatefulElement) return null;
    final state = element.state;
    return state is ScrollableState ? state.position : null;
  }

  bool get _ready {
    final position = _position;
    return position != null && !PuffMotion.of(scrollable).off && position.physics.shouldAcceptUserOffset(position);
  }

  static void _answer(PointerEvent event) {
    final scroll = event as PointerScrollEvent;
    final wheels = _under.reversed.toList();
    _under.clear();
    for (final wheel in wheels) {
      if (wheel._glide(scroll)) {
        scroll.respond(allowPlatformDefault: false);
        return;
      }
    }
  }

  /// False when this view has nowhere to go that way.
  bool _glide(PointerScrollEvent event) {
    final position = _position;
    if (position == null || !_ready) return false;
    final behavior = ScrollConfiguration.of(scrollable);
    final flip =
        event.kind == PointerDeviceKind.mouse && HardwareKeyboard.instance.logicalKeysPressed.any(behavior.pointerAxisModifiers.contains);
    final axis = flip ? flipAxis(position.axis) : position.axis;
    var delta = axis == Axis.horizontal ? event.scrollDelta.dx : event.scrollDelta.dy;
    if (axisDirectionIsReversed(position.axisDirection)) delta = -delta;
    final glide = _glides[position];
    final target = ((glide?.to ?? position.pixels) + delta).clamp(position.minScrollExtent, position.maxScrollExtent);
    if (delta == 0 || (glide == null && target == position.pixels)) return false;
    // A controller of our own glides by itself.
    if (position is PuffSmoothScrollPosition) {
      position.pointerScroll(delta);
      return true;
    }
    glide?.ticker.dispose();
    final from = position.pixels;
    var last = from;
    late final Ticker ticker;
    // Its own ticker, not the Scrollable's, which may not outlive one.
    ticker = Ticker((elapsed) {
      // Gone, given another controller, or moved by something else: a jump,
      // a drag or an animation all take over from the wheel.
      if (!identical(_position, position) || position.isScrollingNotifier.value || position.pixels != last) {
        _stop(position);
        return;
      }
      final t = math.min(1.0, elapsed.inMicroseconds / PuffSmoothScrollController.duration.inMicroseconds);
      final to = from + (target - from) * PuffSmoothScrollController.curve.transform(t);
      position.pointerScroll(to - position.pixels);
      last = position.pixels;
      if (t == 1) _stop(position);
    });
    _glides[position] = (to: target, ticker: ticker);
    ticker.start();
    return true;
  }

  static void _stop(ScrollPosition position) {
    _glides[position]?.ticker.dispose();
    _glides[position] = null;
  }

  static final _glides = Expando<({double to, Ticker ticker})>();
}
