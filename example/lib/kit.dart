import 'package:flutter/widgets.dart';
import 'package:puff/puff.dart';

/// The demo's own look. Puff brings none, so this is what an app would supply.
abstract final class Look {
  static const page = Color(0xFF16181D);
  static const card = Color(0xFF1F2229);
  static const raised = Color(0xFF2A2E37);
  static const line = Color(0xFF363B46);
  static const text = Color(0xFFE9EAEE);
  static const quiet = Color(0xFF9CA2B0);
  static const accent = Color(0xFFF2A65A);
  static const onAccent = Color(0xFF2A1A08);
  static final radius = BorderRadius.circular(10);
}

/// A button: the demo's colours on Puff's press and icon motion.
class Button extends StatefulWidget {
  const Button({super.key, required this.label, required this.onPressed, this.strong = false, this.width, this.icon});

  final String label;
  final VoidCallback? onPressed;
  final bool strong;
  final double? width;
  final Widget? icon;

  @override
  State<Button> createState() => _ButtonState();
}

class _ButtonState extends State<Button> {
  bool _hover = false;
  bool _focus = false;
  int _pulse = 0;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final color = widget.strong ? Look.accent : Look.raised;
    return Semantics(
      button: true,
      enabled: enabled,
      child: FocusableActionDetector(
        enabled: enabled,
        mouseCursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onShowHoverHighlight: (v) => setState(() => _hover = v),
        onShowFocusHighlight: (v) => setState(() => _focus = v),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              setState(() => _pulse++);
              widget.onPressed!();
              return null;
            },
          ),
        },
        child: GestureDetector(
          onTap: widget.onPressed,
          child: PuffPressMotion(
            enabled: enabled,
            pulse: _pulse,
            borderRadius: Look.radius,
            child: PuffIconPlay(
              enabled: enabled,
              child: AnimatedContainer(
                duration: PuffMotion.of(context).css(PuffDurations.color),
                curve: PuffCurves.easeOut,
                width: widget.width,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(
                  color: _hover ? Color.lerp(color, Look.text, 0.1) : color,
                  borderRadius: Look.radius,
                  border: Border.all(color: _focus ? Look.text : const Color(0x00000000), width: 2),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 8,
                  children: [
                    ?widget.icon,
                    Flexible(
                      child: Text(
                        widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: widget.strong ? Look.onAccent : Look.text, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One choice out of a few. The mark slides between them as a shared element.
class Choice<T> extends StatelessWidget {
  const Choice({super.key, required this.tag, required this.options, required this.value, required this.onChanged});

  final Object tag;
  final Map<T, String> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(color: Look.page, borderRadius: Look.radius),
    child: Row(
      children: [
        for (final MapEntry(:key, value: label) in options.entries)
          Expanded(
            child: Semantics(
              button: true,
              selected: key == value,
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(key),
                  child: Stack(
                    children: [
                      if (key == value)
                        Positioned.fill(
                          child: PuffShared(
                            tag: tag,
                            child: DecoratedBox(
                              decoration: BoxDecoration(color: Look.raised, borderRadius: BorderRadius.circular(8)),
                            ),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        child: Center(
                          child: Text(label, style: TextStyle(color: key == value ? Look.text : Look.quiet)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.width, this.padding = const EdgeInsets.all(14)});

  final Widget child;
  final double? width;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    padding: padding,
    decoration: BoxDecoration(
      color: Look.raised,
      borderRadius: Look.radius,
      border: Border.all(color: Look.line),
    ),
    child: child,
  );
}

/// A plus or a chevron drawn by hand, so the demo needs no icon font.
class Glyph extends StatelessWidget {
  const Glyph.plus({super.key, this.color = Look.text}) : _chevron = false;
  const Glyph.chevron({super.key, this.color = Look.text}) : _chevron = true;

  final bool _chevron;
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(size: const Size.square(14), painter: _GlyphPainter(_chevron, color));
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.chevron, this.color);

  final bool chevron;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final s = size.width;
    final path = chevron
        ? (Path()
            ..moveTo(s * 0.2, s * 0.35)
            ..lineTo(s * 0.5, s * 0.65)
            ..lineTo(s * 0.8, s * 0.35))
        : (Path()
            ..moveTo(s * 0.5, s * 0.1)
            ..lineTo(s * 0.5, s * 0.9)
            ..moveTo(s * 0.1, s * 0.5)
            ..lineTo(s * 0.9, s * 0.5));
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_GlyphPainter oldDelegate) => oldDelegate.chevron != chevron || oldDelegate.color != color;
}
