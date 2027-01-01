import 'package:flutter/widgets.dart';

import 'motion.dart';
import 'ease.dart';
import 'presence.dart';

class PuffDisclosure extends StatefulWidget {
  const PuffDisclosure({super.key, required this.open, this.onClosed, required this.child});

  final bool open;

  /// Once it has shut. What was in it may go.
  final VoidCallback? onClosed;
  final Widget child;

  static const openSeconds = 0.4;
  static const closeSeconds = 0.26;

  @override
  State<PuffDisclosure> createState() => _PuffDisclosureState();
}

class _PuffDisclosureState extends State<PuffDisclosure> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, value: widget.open ? 1 : 0);
  int _stagger = 0;

  @override
  void didUpdateWidget(PuffDisclosure oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.open == widget.open) {
      return;
    }
    final motion = PuffMotion.of(context);
    if (widget.open) {
      if (_controller.value <= 0) {
        _stagger += 1;
      }
      _controller.animateTo(1, duration: motion.gsap(PuffDisclosure.openSeconds), curve: PuffEase.out);
    } else {
      _controller.animateTo(0, duration: motion.gsap(PuffDisclosure.closeSeconds), curve: PuffEase.soft).whenCompleteOrCancel(() {
        if (mounted && !widget.open && _controller.value <= 0) {
          widget.onClosed?.call();
        }
      });
    }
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
      child: PuffCascadeHost(cascade: PuffPresenceSpecs.disclosureItems, replay: _stagger, resetOnReplay: false, child: widget.child),
      builder: (context, child) {
        final value = _controller.value.clamp(0.0, 1.0);
        final hidden = value <= 0 && !widget.open;
        final settled = value >= 1;
        return Visibility(
          visible: !hidden,
          maintainState: true,
          child: ClipRect(
            clipBehavior: settled ? Clip.none : Clip.hardEdge,
            child: Align(
              alignment: AlignmentDirectional.topStart,
              widthFactor: 1,
              heightFactor: value,
              child: Opacity(opacity: value, child: child),
            ),
          ),
        );
      },
    );
  }
}

class PuffDisclosureItem extends StatelessWidget {
  const PuffDisclosureItem({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => PuffCascadeItem(role: PuffCascadeRole.disclosure, child: child);
}
