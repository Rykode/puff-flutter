import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'motion.dart';

class PuffSmoothScrollController extends ScrollController {
  PuffSmoothScrollController({super.initialScrollOffset, super.keepScrollOffset, super.debugLabel, super.onAttach, super.onDetach});

  static const duration = Duration(milliseconds: 220);
  static const curve = Curves.easeOutCubic;

  @override
  ScrollPosition createScrollPosition(ScrollPhysics physics, ScrollContext context, ScrollPosition? oldPosition) =>
      PuffSmoothScrollPosition(
        physics: physics,
        context: context,
        initialPixels: initialScrollOffset,
        keepScrollOffset: keepScrollOffset,
        oldPosition: oldPosition,
        debugLabel: debugLabel,
      );
}

class PuffSmoothScrollPosition extends ScrollPositionWithSingleContext {
  PuffSmoothScrollPosition({
    required super.physics,
    required super.context,
    super.initialPixels,
    super.keepScrollOffset,
    super.oldPosition,
    super.debugLabel,
  });

  double? _target;

  bool get _motionOff {
    final element = context.storageContext;
    return !element.mounted || PuffMotion.of(element).off;
  }

  @override
  void pointerScroll(double delta) {
    if (delta == 0.0 || _motionOff) {
      _target = null;
      super.pointerScroll(delta);
      return;
    }
    final pending = activity is DrivenScrollActivity ? _target : null;
    final target = ((pending ?? pixels) + delta).clamp(minScrollExtent, maxScrollExtent);
    if (target == pixels && pending == null) {
      return;
    }
    _target = target;
    updateUserScrollDirection(-delta > 0.0 ? ScrollDirection.forward : ScrollDirection.reverse);
    final glide = _Glide(
      this,
      from: pixels,
      to: target,
      duration: PuffSmoothScrollController.duration,
      curve: PuffSmoothScrollController.curve,
      vsync: context.vsync,
    );
    beginActivity(glide);
    glide.done.whenComplete(() {
      if (_target == target) {
        _target = null;
      }
    });
  }
}

/// A glide that leaves what it moves clickable, as a jump does.
class _Glide extends DrivenScrollActivity {
  _Glide(super.delegate, {required super.from, required super.to, required super.duration, required super.curve, required super.vsync});

  @override
  bool get shouldIgnorePointer => false;
}

class PuffScrollView extends StatefulWidget {
  const PuffScrollView({
    super.key,
    this.controller,
    this.padding,
    this.scrollDirection = Axis.vertical,
    this.physics,
    this.primary,
    this.child,
  });

  final ScrollController? controller;
  final EdgeInsetsGeometry? padding;
  final Axis scrollDirection;
  final ScrollPhysics? physics;
  final bool? primary;
  final Widget? child;

  @override
  State<PuffScrollView> createState() => _PuffScrollViewState();
}

class _PuffScrollViewState extends State<PuffScrollView> {
  PuffSmoothScrollController? _own;

  ScrollController? get _controller => widget.controller ?? (widget.primary == true ? null : (_own ??= PuffSmoothScrollController()));

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    controller: _controller,
    padding: widget.padding,
    scrollDirection: widget.scrollDirection,
    physics: widget.physics,
    primary: widget.primary,
    child: widget.child,
  );
}
