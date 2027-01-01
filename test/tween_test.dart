import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puff/puff.dart';

Opacity? _opacity(WidgetTester tester) {
  final finder = find.byType(Opacity);
  return finder.evaluate().isEmpty ? null : tester.widget<Opacity>(finder.first);
}

Widget _host(Widget child, {PuffMotionPrefs prefs = const PuffMotionPrefs(speed: 1), bool reduced = false}) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: MediaQuery(
      data: MediaQueryData(disableAnimations: reduced),
      child: PuffMotion(prefs: prefs, child: child),
    ),
  );
}

void main() {
  test('timing follows the GSAP global time scale', () {
    const base = PuffMotionData();
    expect(base.speed, 1.5);
    expect(base.gsap(0.75), const Duration(milliseconds: 500));
    expect(const PuffMotionData(prefs: PuffMotionPrefs(intensity: PuffMotionIntensity.subtle)).speed, closeTo(2.7, 1e-12));
    expect(const PuffMotionData(osReduced: true).timeScale, 40);
    expect(const PuffMotionData(prefs: PuffMotionPrefs(intensity: PuffMotionIntensity.none)).off, isTrue);
    expect(const PuffMotionData(prefs: PuffMotionPrefs(intensity: PuffMotionIntensity.subtle)).flourishes, isFalse);
    expect(const PuffMotionData().css(const Duration(milliseconds: 300)), const Duration(milliseconds: 200));
    expect(const PuffMotionData(osReduced: true).css(const Duration(milliseconds: 300)).inMicroseconds, 10);
    expect(puffStaggerAmount(0, 5, 0.12), 0);
    expect(puffStaggerAmount(4, 5, 0.12), closeTo(0.12, 1e-12));
    expect(puffStaggerAmount(0, 1, 0.12), 0);
  });

  testWidgets('a from tween holds its start pose through the delay, then eases in', (tester) async {
    await tester.pumpWidget(
      _host(
        PuffFrom(
          from: const PuffPose(opacity: 0),
          delay: 0.2,
          duration: 0.4,
          ease: GsapEase('none'),
          child: const SizedBox(width: 10, height: 10),
        ),
      ),
    );
    expect(_opacity(tester)!.opacity, 0);
    await tester.pump(const Duration(milliseconds: 150));
    expect(_opacity(tester)!.opacity, 0);
    await tester.pump(const Duration(milliseconds: 250));
    expect(_opacity(tester)!.opacity, closeTo(0.5, 0.01));
    await tester.pump(const Duration(milliseconds: 250));
    expect(_opacity(tester)!.opacity, 1);
  });

  testWidgets('motion off skips the tween unless it runs when off', (tester) async {
    await tester.pumpWidget(_host(PuffFrom(from: const PuffPose(opacity: 0), duration: 1, child: const SizedBox()), reduced: true));
    expect(_opacity(tester)!.opacity, 1);
    await tester.pumpWidget(
      _host(
        PuffFrom(
          key: const ValueKey('b'),
          from: const PuffPose(opacity: 0),
          duration: 1,
          ease: GsapEase('none'),
          runWhenOff: true,
          child: const SizedBox(),
        ),
        reduced: true,
      ),
    );
    await tester.pump(const Duration(milliseconds: 12));
    expect(_opacity(tester)!.opacity, closeTo(0.48, 0.02));
    await tester.pump(const Duration(milliseconds: 20));
    expect(_opacity(tester)!.opacity, 1);
  });
}
