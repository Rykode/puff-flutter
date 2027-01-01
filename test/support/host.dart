import 'package:flutter/widgets.dart';
import 'package:puff/puff.dart';

/// An app with nothing in it but Puff: no design system, so a test sees only
/// what the package does.
class TestApp extends StatelessWidget {
  const TestApp({
    super.key,
    required this.child,
    this.prefs = const PuffMotionPrefs(speed: 1),
    this.reduced = false,
    this.direction = TextDirection.ltr,
  });

  final Widget child;
  final PuffMotionPrefs prefs;
  final bool reduced;
  final TextDirection direction;

  @override
  Widget build(BuildContext context) => WidgetsApp(
    color: const Color(0xFF000000),
    debugShowCheckedModeBanner: false,
    pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
    home: PuffMotion(
      prefs: prefs,
      osReduced: reduced,
      child: Directionality(
        textDirection: direction,
        child: SizedBox.expand(child: child),
      ),
    ),
  );
}

/// The least a button needs to carry Puff's press: a tap, a key and a focus.
class TestPressable extends StatefulWidget {
  const TestPressable({super.key, required this.onPressed, required this.child, this.ripple = true});

  final VoidCallback? onPressed;
  final Widget child;
  final bool ripple;

  @override
  State<TestPressable> createState() => _TestPressableState();
}

class _TestPressableState extends State<TestPressable> {
  int _pulse = 0;

  void _key() {
    setState(() => _pulse += 1);
    widget.onPressed!();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final button = FocusableActionDetector(
      enabled: enabled,
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => _key()),
        ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(onInvoke: (_) => _key()),
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onPressed,
        child: PuffPressMotion(
          enabled: enabled,
          ripple: widget.ripple,
          pulse: _pulse,
          borderRadius: BorderRadius.circular(8),
          child: widget.child,
        ),
      ),
    );
    return PuffIntroItem.participates(context) ? PuffIntroItem(child: button) : button;
  }
}
