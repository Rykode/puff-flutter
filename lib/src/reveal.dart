import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'ease.dart';
import 'motion.dart';
import 'tween.dart';

const puffRevealMaxBatch = 120;
const puffRevealBlurLimit = 24;
const puffRevealDuration = 0.75;
const puffRevealPaneFade = 0.4;
const puffRevealViewDelay = 0.05;

double puffRevealDelay(int index, {double base = 0}) => base + math.min(index * 0.035, 0.8);

double puffScrollRevealDelay(int index) => math.min(index * 0.06, 0.5);

abstract final class PuffLiveReveal {
  static final ValueNotifier<bool> _live = ValueNotifier(false);
  static final Set<int> _held = {};
  static bool _tracking = false;

  static ValueListenable<bool> get listenable => _live;

  static bool get live => _live.value;

  static void enable() => _live.value = true;

  static bool get pointerHeld => _held.isNotEmpty;

  static void ensurePointerTracking() {
    if (_tracking) {
      return;
    }
    _tracking = true;
    GestureBinding.instance.pointerRouter.addGlobalRoute(_route);
  }

  static void _route(PointerEvent event) {
    if (event is PointerDownEvent) {
      _held.add(event.pointer);
    } else if (event is PointerUpEvent || event is PointerCancelEvent) {
      _held.remove(event.pointer);
    }
  }

  @visibleForTesting
  static void reset() {
    _live.value = false;
    _held.clear();
  }
}

enum PuffRevealKind { standard, tile, heading, fade }

@immutable
class PuffRevealSpec {
  const PuffRevealSpec({required this.from, required this.duration, required this.ease});

  final PuffPose from;
  final double duration;
  final Curve ease;
}

PuffRevealSpec puffRevealSpec({
  PuffRevealKind kind = PuffRevealKind.standard,
  PuffViewEntrance entrance = PuffViewEntrance.slide,
  bool fromScroll = false,
  bool blur = true,
  bool blurAllowed = true,
  bool ownOpacity = false,
  bool canTransform = true,
}) {
  var from = PuffPose(opacity: ownOpacity ? 1 : 0);
  var duration = puffRevealDuration;
  Curve ease = PuffEase.out;
  if (canTransform && kind != PuffRevealKind.fade && entrance != PuffViewEntrance.fade) {
    switch (kind) {
      case PuffRevealKind.tile:
        from = from.copyWith(scale: 0.3, rotation: -16);
        ease = PuffEase.pop;
        duration = 0.85;
      case PuffRevealKind.heading:
        from = entrance == PuffViewEntrance.slide ? from.copyWith(y: 20, clipBottom: 1) : from.copyWith(scale: 0.96);
      case PuffRevealKind.standard || PuffRevealKind.fade:
        if (entrance == PuffViewEntrance.scale) {
          from = from.copyWith(scale: 0.92);
          ease = PuffEase.spring;
        } else {
          from = from.copyWith(y: fromScroll ? 40 : 26, scale: 0.96, blur: blur && blurAllowed ? 4 : 0);
        }
    }
  }
  return PuffRevealSpec(from: from, duration: duration, ease: ease);
}

class PuffRevealGroup extends InheritedWidget {
  const PuffRevealGroup({super.key, required this.id, required super.child});

  final Object id;

  static Object? maybeOf(BuildContext context) => context.getInheritedWidgetOfExactType<PuffRevealGroup>()?.id;

  @override
  bool updateShouldNotify(PuffRevealGroup oldWidget) => id != oldWidget.id;
}

class PuffRevealSkip extends StatelessWidget {
  const PuffRevealSkip({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => _PuffRevealScopeMarker(state: null, child: child);
}

class PuffRevealScope extends StatefulWidget {
  const PuffRevealScope({super.key, required this.child, this.active = true, this.replay, this.fadePane = true});

  final Widget child;
  final bool active;
  final Object? replay;
  final bool fadePane;

  static PuffRevealScopeState? maybeOf(BuildContext context) => context.getInheritedWidgetOfExactType<_PuffRevealScopeMarker>()?.state;

  static void flushAll() {
    for (final scope in PuffRevealScopeState._scopes.toList()) {
      scope.flushPending();
    }
  }

  @override
  State<PuffRevealScope> createState() => PuffRevealScopeState();
}

class PuffRevealScopeState extends State<PuffRevealScope> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static final Set<PuffRevealScopeState> _scopes = {};

  late final AnimationController _pane = AnimationController(vsync: this, value: 1);
  late final Animation<double> _paneOpacity = CurvedAnimation(parent: _pane, curve: PuffEase.soft);
  final List<_PuffRevealState> _items = [];
  final List<_PuffRevealState> _fresh = [];
  final Set<_PuffRevealState> _pending = {};
  final Set<Object> _seen = {};
  PuffMotionData _motion = const PuffMotionData();
  bool _hasMotion = false;
  bool _viewQueued = false;
  bool _processScheduled = false;
  bool _checkScheduled = false;

  int get pendingCount => _pending.length;

  bool get paneFading => _pane.isAnimating;

  @override
  void initState() {
    super.initState();
    _scopes.add(this);
    PuffLiveReveal.ensurePointerTracking();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = PuffMotion.of(context);
    final first = !_hasMotion;
    _motion = next;
    _hasMotion = true;
    if (first) {
      if (widget.active) {
        _requestView();
      }
      return;
    }
    final prefs = next.prefs;
    if (!prefs.scrollReveal || prefs.entrance == PuffViewEntrance.none || prefs.intensity == PuffMotionIntensity.none) {
      flushPending();
    }
  }

  @override
  void didUpdateWidget(PuffRevealScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && (!oldWidget.active || widget.replay != oldWidget.replay)) {
      _requestView();
    }
  }

  @override
  void didChangeMetrics() {
    if (_pending.isNotEmpty) {
      _scheduleCheck();
    }
  }

  @override
  void dispose() {
    _scopes.remove(this);
    WidgetsBinding.instance.removeObserver(this);
    _pane.dispose();
    super.dispose();
  }

  void replay() => _requestView();

  void _requestView() {
    if (!_motion.entranceOn || _pane.isAnimating) {
      return;
    }
    _viewQueued = true;
    if (widget.fadePane) {
      _pane.value = 0;
    }
    _scheduleProcess();
  }

  bool _register(_PuffRevealState item) {
    _items.add(item);
    final identity = item.identity;
    if (_seen.contains(identity) && !_viewQueued) {
      return false;
    }
    _fresh.add(item);
    _scheduleProcess();
    if (!_motion.entranceOn || item.widget.ownOpacity) {
      return false;
    }
    return _viewQueued || (PuffLiveReveal.live && !PuffLiveReveal.pointerHeld);
  }

  void _unregister(_PuffRevealState item) {
    _items.remove(item);
    _fresh.remove(item);
    _pending.remove(item);
  }

  void _scheduleProcess() {
    if (_processScheduled) {
      return;
    }
    _processScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _processScheduled = false;
      if (mounted) {
        _process();
      }
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  void _process() {
    if (_viewQueued) {
      _viewQueued = false;
      _fresh.clear();
      final batch = _items.toList();
      _seen
        ..clear()
        ..addAll(batch.map((item) => item.identity));
      if (!_motion.entranceOn) {
        _pane.value = 1;
        _showAll(batch);
        return;
      }
      if (widget.fadePane) {
        _pane.duration = _motion.gsap(puffRevealPaneFade);
        _pane.forward(from: 0);
      }
      _animateIn(batch, baseDelay: puffRevealViewDelay);
      return;
    }
    if (_fresh.isEmpty) {
      return;
    }
    final batch = _fresh.toList();
    _fresh.clear();
    _seen.addAll(batch.map((item) => item.identity));
    if (PuffLiveReveal.live && !PuffLiveReveal.pointerHeld) {
      _animateIn(batch);
    } else {
      _showAll(batch);
    }
  }

  void _showAll(Iterable<_PuffRevealState> items) {
    for (final item in items) {
      if (!_pending.contains(item) && !item.playing) {
        item._show();
      }
    }
  }

  void _animateIn(List<_PuffRevealState> elements, {double baseDelay = 0}) {
    final motion = _motion;
    if (!motion.entranceOn) {
      _showAll(elements);
      return;
    }
    var list = elements;
    final groups = {for (final item in list) ?item.groupId};
    if (groups.length > motion.prefs.threshold) {
      for (final item in list) {
        item.thresholdSkipped = item.groupId != null;
      }
      _showAll(list.where((item) => item.groupId != null));
      list = list.where((item) => item.groupId == null).toList();
    } else {
      for (final item in list) {
        item.thresholdSkipped = false;
      }
    }
    final batch = list.take(puffRevealMaxBatch).where((item) => !_pending.contains(item) && !item.playing).toList();
    _showAll(list.skip(puffRevealMaxBatch));
    var index = 0;
    for (final item in batch) {
      final rect = item.globalRect();
      if (rect == null || rect.width == 0 || rect.height == 0) {
        item._show();
        continue;
      }
      if (!rect.overlaps(item.viewport())) {
        if (motion.prefs.scrollReveal) {
          _defer(item);
        } else {
          item._show();
        }
        continue;
      }
      item._play(motion, puffRevealDelay(index, base: baseDelay), fromScroll: false, blur: index < puffRevealBlurLimit);
      index += 1;
    }
  }

  void _defer(_PuffRevealState item) {
    if (item.widget.ownOpacity) {
      item._show();
      return;
    }
    _pending.add(item);
    item._setPending(true);
  }

  void flushPending() {
    if (_pending.isEmpty) {
      return;
    }
    final items = _pending.toList();
    _pending.clear();
    for (final item in items) {
      item._setPending(false);
      item._show();
    }
  }

  void _scheduleCheck() {
    if (_checkScheduled) {
      return;
    }
    _checkScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _checkScheduled = false;
      if (mounted) {
        _checkPending();
      }
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  void _checkPending() {
    var index = 0;
    for (final item in _pending.toList()) {
      final rect = item.globalRect();
      if (rect == null || !rect.overlaps(item.viewport())) {
        continue;
      }
      _pending.remove(item);
      item._setPending(false);
      item._play(_motion, puffScrollRevealDelay(index), fromScroll: true, blur: index < puffRevealBlurLimit);
      index += 1;
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget child = _PuffRevealScopeMarker(state: this, child: widget.child);
    if (widget.fadePane) {
      child = FadeTransition(opacity: _paneOpacity, child: child);
    }
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (_) {
        if (_pending.isNotEmpty) {
          _scheduleCheck();
        }
        return false;
      },
      child: child,
    );
  }
}

class _PuffRevealScopeMarker extends InheritedWidget {
  const _PuffRevealScopeMarker({required this.state, required super.child});

  final PuffRevealScopeState? state;

  @override
  bool updateShouldNotify(_PuffRevealScopeMarker oldWidget) => state != oldWidget.state;
}

class PuffReveal extends StatefulWidget {
  const PuffReveal({
    super.key,
    required this.child,
    this.kind = PuffRevealKind.standard,
    this.id,
    this.groupId,
    this.ownOpacity = false,
    this.canTransform = true,
  });

  final Widget child;
  final PuffRevealKind kind;
  final Object? id;
  final Object? groupId;
  final bool ownOpacity;
  final bool canTransform;

  @override
  State<PuffReveal> createState() => _PuffRevealState();
}

enum _Phase { shown, hidden, playing }

class _PuffRevealState extends State<PuffReveal> with SingleTickerProviderStateMixin {
  final GlobalKey _childKey = GlobalKey();
  PuffRevealScopeState? _scope;
  PuffTimeline? _timeline;
  Animation<double>? _track;
  PuffPose _from = PuffPose.identity;
  _Phase _phase = _Phase.shown;
  bool _registered = false;
  bool _pendingScroll = false;
  List<ScrollableState> _scrollables = const [];
  Object? _inheritedGroup;
  bool thresholdSkipped = false;

  Object get identity => widget.id ?? this;

  Object? get groupId => widget.groupId ?? _inheritedGroup;

  bool get playing => _phase == _Phase.playing;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scrollables = <ScrollableState>[];
    var scrollable = context.findAncestorStateOfType<ScrollableState>();
    while (scrollable != null) {
      scrollables.add(scrollable);
      scrollable = scrollable.context.findAncestorStateOfType<ScrollableState>();
    }
    if (_pendingScroll) {
      _listen(false);
      _scrollables = scrollables;
      _listen(true);
    } else {
      _scrollables = scrollables;
    }
    _inheritedGroup = PuffRevealGroup.maybeOf(context);
    if (!_registered) {
      _registered = true;
      _scope = PuffRevealScope.maybeOf(context);
      if (_scope?._register(this) ?? false) {
        _phase = _Phase.hidden;
      }
    }
  }

  @override
  void dispose() {
    if (_pendingScroll) {
      _listen(false);
    }
    _scope?._unregister(this);
    _timeline?.dispose();
    super.dispose();
  }

  void _listen(bool on) {
    for (final scrollable in _scrollables) {
      if (on) {
        scrollable.position.addListener(_onScroll);
      } else {
        scrollable.position.removeListener(_onScroll);
      }
    }
  }

  void _onScroll() => _scope?._scheduleCheck();

  Rect? globalRect() {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) {
      return null;
    }
    return MatrixUtils.transformRect(box.getTransformTo(null), Offset.zero & box.size);
  }

  Rect viewport() {
    final view = View.maybeOf(context);
    // Not MediaQuery: an app that scales what it draws changes that, and these are places in the window.
    var clip = Offset.zero & (view == null ? Size.infinite : view.physicalSize / view.devicePixelRatio);
    for (final scrollable in _scrollables) {
      final box = scrollable.context.findRenderObject();
      if (box is RenderBox && box.hasSize && box.attached) {
        clip = clip.intersect(MatrixUtils.transformRect(box.getTransformTo(null), Offset.zero & box.size));
      }
    }
    return clip;
  }

  void _setPending(bool pending) {
    if (pending == _pendingScroll) {
      return;
    }
    _pendingScroll = pending;
    _listen(pending);
    if (pending && mounted) {
      setState(() => _phase = _Phase.hidden);
    }
  }

  void _show() {
    if (!mounted || _phase == _Phase.shown) {
      return;
    }
    _timeline?.controller.stop();
    setState(() => _phase = _Phase.shown);
  }

  void _play(PuffMotionData motion, double delay, {required bool fromScroll, required bool blur}) {
    if (!mounted) {
      return;
    }
    final spec = puffRevealSpec(
      kind: widget.kind,
      entrance: motion.prefs.entrance,
      fromScroll: fromScroll,
      blur: blur,
      blurAllowed: motion.blur,
      ownOpacity: widget.ownOpacity,
      canTransform: widget.canTransform,
    );
    final timeline = _timeline ??= PuffTimeline(vsync: this);
    timeline.clear();
    _track = timeline.add(PuffTrack(start: delay, duration: spec.duration, ease: spec.ease));
    _from = spec.from;
    setState(() => _phase = _Phase.playing);
    timeline.play(motion).whenCompleteOrCancel(() {
      if (mounted && _phase == _Phase.playing && timeline.controller.isCompleted) {
        setState(() => _phase = _Phase.shown);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final child = KeyedSubtree(key: _childKey, child: widget.child);
    switch (_phase) {
      case _Phase.shown:
        return child;
      case _Phase.hidden:
        return Opacity(opacity: 0, child: child);
      case _Phase.playing:
        return PuffPoseTransition(animation: _track!, from: _from, child: child);
    }
  }
}
