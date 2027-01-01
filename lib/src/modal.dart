/// A dialog's route: the dimming, the box and its parts on one clock.
library;

import 'package:flutter/widgets.dart';

import 'motion.dart';
import 'presence.dart';

Widget puffModalPart(Widget part) {
  if (part is Spacer) {
    return part;
  }
  if (part is Flexible) {
    return Flexible(
      key: part.key,
      flex: part.flex,
      fit: part.fit,
      child: PuffCascadeItem(child: part.child),
    );
  }
  return PuffCascadeItem(child: part);
}

class PuffModalRoute<T> extends PopupRoute<T> {
  PuffModalRoute({
    required this.builder,
    super.settings,
    super.traversalEdgeBehavior,
    this.motion = const PuffMotionData(),
    this.barrierDismissible = false,
    this.barrierLabel,
  });

  final WidgetBuilder builder;
  final PuffMotionData motion;

  static PuffPresenceSpec get spec => PuffPresenceSpecs.modal;

  @override
  Color? get barrierColor => null;

  /// Whether Escape closes it. A click on the dimming is the frame's to answer.
  @override
  final bool barrierDismissible;

  @override
  final String? barrierLabel;

  @override
  Duration get transitionDuration => motion.off ? Duration.zero : motion.gsap(spec.enterLength);

  @override
  Duration get reverseTransitionDuration => motion.off ? Duration.zero : motion.gsap(spec.exitLength);

  @override
  bool didPop(T? result) {
    final controller = this.controller;
    if (controller != null && !motion.off && controller.value > 0 && controller.value < 1) {
      controller.reverseDuration = Duration(microseconds: (reverseTransitionDuration.inMicroseconds / controller.value).round());
    }
    return super.didPop(result);
  }

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) => PuffMotion(
    prefs: motion.prefs,
    osReduced: motion.osReduced,
    child: Builder(builder: builder),
  );

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) {
    return _PuffModalTransition(animation: animation, child: child);
  }
}

class _PuffRouteClock extends ChangeNotifier implements PuffPresenceClock {
  _PuffRouteClock(this.animation) {
    animation.addListener(notifyListeners);
    animation.addStatusListener(_onStatus);
    if (animation.status == AnimationStatus.reverse) {
      _exitFrom = animation.value;
    }
  }

  final Animation<double> animation;
  double? _exitFrom;

  PuffPresenceSpec get _spec => PuffModalRoute.spec;

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.reverse) {
      _exitFrom ??= animation.value;
    } else if (status == AnimationStatus.forward) {
      _exitFrom = null;
    }
  }

  @override
  bool get exiting => _exitFrom != null;

  @override
  double get time {
    final from = _exitFrom;
    if (from == null) {
      return animation.value * _spec.enterLength;
    }
    if (from <= 0) {
      return _spec.exitLength;
    }
    return ((from - animation.value) / from).clamp(0.0, 1.0) * _spec.exitLength;
  }

  @override
  double get enteredAt => (_exitFrom ?? animation.value) * _spec.enterLength;

  @override
  void dispose() {
    animation.removeListener(notifyListeners);
    animation.removeStatusListener(_onStatus);
    super.dispose();
  }
}

class _PuffModalTransition extends StatefulWidget {
  const _PuffModalTransition({required this.animation, required this.child});

  final Animation<double> animation;
  final Widget child;

  @override
  State<_PuffModalTransition> createState() => _PuffModalTransitionState();
}

class _PuffModalTransitionState extends State<_PuffModalTransition> {
  late _PuffRouteClock _clock = _PuffRouteClock(widget.animation);
  final PuffCascadeRegistry _registry = PuffCascadeRegistry();

  @override
  void initState() {
    super.initState();
    widget.animation.addStatusListener(_onStatus);
  }

  @override
  void didUpdateWidget(_PuffModalTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation) {
      oldWidget.animation.removeStatusListener(_onStatus);
      widget.animation.addStatusListener(_onStatus);
      _clock.dispose();
      _clock = _PuffRouteClock(widget.animation);
    }
  }

  void _onStatus(AnimationStatus status) {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    widget.animation.removeStatusListener(_onStatus);
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final exiting = _clock.exiting;
    return PuffPresenceScope(
      clock: _clock,
      spec: PuffModalRoute.spec,
      registry: _registry,
      parent: PuffPresenceScope.maybeOf(context),
      child: IgnorePointer(
        ignoring: exiting,
        child: ExcludeFocus(
          excluding: exiting,
          child: PuffPresenceLayerView(layer: PuffModalRoute.spec.layer, child: widget.child),
        ),
      ),
    );
  }
}

/// Opens [builder] over everything with a dialog's motion. Give it a
/// [PuffModalFrame], and put [PuffCascadeItem] or [puffModalPart] round the parts
/// that are to follow one another in.
Future<T?> showPuffModal<T>(BuildContext context, WidgetBuilder builder, {bool useRootNavigator = true, RouteSettings? settings}) {
  final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
  final themes = InheritedTheme.capture(from: context, to: navigator.context);
  return navigator.push(
    PuffModalRoute<T>(
      settings: settings,
      motion: PuffMotion.of(context),
      builder: (routeContext) => themes.wrap(Builder(builder: builder)),
    ),
  );
}

/// The dimming behind a dialog and the box in the middle of it. The box itself is
/// yours: Puff only moves it.
class PuffModalFrame extends StatelessWidget {
  const PuffModalFrame({
    super.key,
    required this.child,
    this.scrim = const Color(0xB3000000),
    this.onDismiss,
    this.padding = const EdgeInsets.all(16),
    this.semanticLabel,
  });

  final Widget child;
  final Color scrim;

  /// A click on the dimming. Null leaves the dialog up.
  final VoidCallback? onDismiss;
  final EdgeInsetsGeometry padding;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onDismiss,
        child: ColoredBox(color: scrim),
      ),
      Padding(
        padding: padding,
        child: Center(
          child: Semantics(
            scopesRoute: true,
            namesRoute: semanticLabel != null,
            explicitChildNodes: true,
            label: semanticLabel,
            child: PuffPresenceLayerView(layer: PuffPresenceSpecs.modalPanel, child: child),
          ),
        ),
      ),
    ],
  );
}
