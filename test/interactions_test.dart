import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puff/puff.dart';

import 'support/host.dart';

const _speed1 = PuffMotionPrefs(speed: 1);

Widget _host(Widget child, {PuffMotionPrefs prefs = _speed1, bool reduced = false}) => TestApp(
  prefs: prefs,
  reduced: reduced,
  child: Center(child: child),
);

Widget _button(double width, {double height = 36, VoidCallback? onPressed, Key? key, bool ripple = true}) => TestPressable(
  key: key,
  onPressed: onPressed ?? () {},
  ripple: ripple,
  child: SizedBox(width: width, height: height),
);

PuffPressMotionState _motion(WidgetTester tester, [Finder? within]) => tester.state<PuffPressMotionState>(
  within == null ? find.byType(PuffPressMotion).first : find.descendant(of: within, matching: find.byType(PuffPressMotion)).first,
);

void main() {
  setUp(PuffLiveReveal.reset);

  test('press scale depends on width', () {
    expect(PuffPressTiming.pressScale(300), 0.985);
    expect(PuffPressTiming.pressScale(261), 0.985);
    expect(PuffPressTiming.pressScale(260), 0.955);
    expect(PuffPressTiming.pressScale(91), 0.955);
    expect(PuffPressTiming.pressScale(90), 0.88);
    expect(puffRippleDiameter(const Size(30, 40)), 100);
  });

  for (final (width, scale) in [(300.0, 0.985), (120.0, 0.955), (40.0, 0.88)]) {
    testWidgets('press squashes a ${width.toInt()}px button to $scale and releases elastically', (tester) async {
      await tester.pumpWidget(_host(_button(width)));
      final gesture = await tester.startGesture(tester.getCenter(find.byType(TestPressable)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(_motion(tester).scale, closeTo(scale, 1e-9));
      await gesture.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final mid = _motion(tester).scale;
      expect(mid, isNot(closeTo(scale, 1e-3)));
      await tester.pump(const Duration(milliseconds: 750));
      expect(_motion(tester).scale, 1);
    });
  }

  testWidgets('ripple needs the ripple pref and full intensity', (tester) async {
    await tester.pumpWidget(_host(_button(120)));
    await tester.startGesture(tester.getCenter(find.byType(TestPressable)));
    await tester.pump();
    expect(_motion(tester).rippleCount, 1);
    await tester.pump(const Duration(milliseconds: 650));
    await tester.pump();
    expect(_motion(tester).rippleCount, 0);
    await tester.pumpAndSettle();

    await tester.pumpWidget(
      _host(
        _button(120, key: const ValueKey('subtle')),
        prefs: _speed1.copyWith(intensity: PuffMotionIntensity.subtle),
      ),
    );
    final subtle = await tester.startGesture(tester.getCenter(find.byType(TestPressable)));
    await tester.pump();
    expect(_motion(tester).rippleCount, 0);
    await subtle.up();
    await tester.pumpAndSettle();

    await tester.pumpWidget(_host(_button(120, key: const ValueKey('pref')), prefs: _speed1.copyWith(ripple: false)));
    final pref = await tester.startGesture(tester.getCenter(find.byType(TestPressable)));
    await tester.pump();
    expect(_motion(tester).rippleCount, 0);
    await pref.up();
    await tester.pumpAndSettle();
  });

  testWidgets('ripple opt-outs and the minimum size', (tester) async {
    await tester.pumpWidget(_host(PuffNoRipple(child: _button(120))));
    var gesture = await tester.startGesture(tester.getCenter(find.byType(TestPressable)));
    await tester.pump();
    expect(_motion(tester).rippleCount, 0);
    await gesture.up();
    await tester.pumpAndSettle();

    await tester.pumpWidget(_host(_button(120, key: const ValueKey('flag'), ripple: false)));
    gesture = await tester.startGesture(tester.getCenter(find.byType(TestPressable)));
    await tester.pump();
    expect(_motion(tester).rippleCount, 0);
    await gesture.up();
    await tester.pumpAndSettle();

    await tester.pumpWidget(_host(_button(17, height: 20, key: const ValueKey('small'))));
    gesture = await tester.startGesture(tester.getCenter(find.byType(TestPressable)));
    await tester.pump();
    expect(_motion(tester).rippleCount, 0);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('press needs the press pref and motion on; disabled buttons never move', (tester) async {
    Future<double> pressed(Widget widget) async {
      await tester.pumpWidget(widget);
      final gesture = await tester.startGesture(tester.getCenter(find.byType(TestPressable)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      final scale = _motion(tester).scale;
      await gesture.up();
      await tester.pumpAndSettle();
      return scale;
    }

    expect(await pressed(_host(_button(120), prefs: _speed1.copyWith(press: false))), 1);
    expect(await pressed(_host(_button(120, key: const ValueKey('off')), reduced: true)), 1);
    expect(
      await pressed(
        _host(
          _button(120, key: const ValueKey('none')),
          prefs: _speed1.copyWith(intensity: PuffMotionIntensity.none),
        ),
      ),
      1,
    );
    expect(await pressed(_host(TestPressable(onPressed: null, child: const SizedBox(width: 120, height: 36)))), 1);
    expect(
      await pressed(
        _host(
          _button(120, key: const ValueKey('subtle')),
          prefs: _speed1.copyWith(intensity: PuffMotionIntensity.subtle),
        ),
      ),
      0.955,
    );
  });

  testWidgets('only the innermost pressable reacts', (tester) async {
    await tester.pumpWidget(
      _host(
        TestPressable(
          key: const ValueKey('outer'),
          onPressed: () {},
          child: SizedBox(
            width: 300,
            height: 80,
            child: Center(child: _button(60, key: const ValueKey('inner'))),
          ),
        ),
      ),
    );
    final gesture = await tester.startGesture(tester.getCenter(find.byKey(const ValueKey('inner'))));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(_motion(tester, find.byKey(const ValueKey('inner'))).scale, closeTo(0.88, 1e-9));
    expect(_motion(tester).scale, 1);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('Enter and Space pulse the focused pressable', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_host(_button(120, onPressed: () => taps += 1)));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(taps, 1);
    expect(_motion(tester).scale, closeTo(0.92, 1e-9));
    await tester.pump(const Duration(milliseconds: 300));
    expect(_motion(tester).scale, isNot(0.92));
    await tester.pump(const Duration(milliseconds: 500));
    expect(_motion(tester).scale, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(taps, 2);
    expect(_motion(tester).scale, closeTo(0.92, 1e-9));
    await tester.pumpAndSettle();

    await tester.pumpWidget(
      _host(
        _button(120, key: const ValueKey('nopress'), onPressed: () => taps += 1),
        prefs: _speed1.copyWith(press: false),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(taps, 3);
    expect(_motion(tester).scale, 1);
  });

  testWidgets('spin turns and grows, then clears; skipped when motion is off', (tester) async {
    Widget build(int trigger, {bool reduced = false}) => _host(
      PuffSpin(
        trigger: trigger,
        child: const SizedBox(key: ValueKey('icon'), width: 20, height: 20),
      ),
      reduced: reduced,
    );
    Matrix4 matrix() =>
        tester.widget<Transform>(find.ancestor(of: find.byKey(const ValueKey('icon')), matching: find.byType(Transform)).first).transform;
    await tester.pumpWidget(build(0));
    expect(matrix(), Matrix4.identity());
    await tester.pumpWidget(build(1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(matrix(), isNot(Matrix4.identity()));
    await tester.pump(const Duration(milliseconds: 700));
    expect(matrix(), Matrix4.identity());
    await tester.pumpWidget(build(2, reduced: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(matrix(), Matrix4.identity());
  });

  group('drag feel', () {
    test('constants', () {
      expect(PuffDragFeel.activationDistance, 7);
      expect(PuffDragFeel.ghostOpacity, 0.22);
      expect(PuffDragFeel.reflow.duration, const Duration(milliseconds: 220));
      expect(PuffDragFeel.drop.duration, const Duration(milliseconds: 260));
      expect(PuffDragFeel.curve, const Cubic(0.22, 1, 0.36, 1));
      expect(PuffDragFeel.liftScale, 1.02);
      expect(PuffDragFeel.dropEndScale(1.02), closeTo(1 / 1.02, 1e-12));
      expect(PuffDragFeel.dropLine.height, 2);
      expect(PuffDragFeel.dropLine.dot, 4);
      expect(PuffDragFeel.dropLine.glow, isFalse);
      expect(puffAutoScrollConfig.thresholdX, 0.12);
      expect(puffAutoScrollConfig.thresholdY, 0.12);
      expect(puffAutoScrollConfig.acceleration, 10);
    });

    testWidgets('lift scales to 1.02 over the CSS duration and stays', (tester) async {
      double scale() => tester
          .widget<Transform>(find.ancestor(of: find.byKey(const ValueKey('card')), matching: find.byType(Transform)).first)
          .transform
          .entry(0, 0);
      await tester.pumpWidget(_host(const PuffDragLift(child: SizedBox(key: ValueKey('card'), width: 100, height: 40))));
      expect(scale(), 1);
      await tester.pump(const Duration(milliseconds: 100));
      expect(scale(), greaterThan(1));
      await tester.pump(const Duration(milliseconds: 200));
      expect(scale(), closeTo(1.02, 1e-9));
      await tester.pumpWidget(
        _host(
          const PuffDragLift(
            key: ValueKey('r'),
            child: SizedBox(key: ValueKey('card'), width: 100, height: 40),
          ),
          reduced: true,
        ),
      );
      await tester.pump(const Duration(milliseconds: 1));
      expect(scale(), closeTo(1.02, 1e-9));
    });

    testWidgets('ghost dims the source', (tester) async {
      await tester.pumpWidget(_host(const PuffDragGhost(ghost: true, child: SizedBox(width: 10, height: 10))));
      expect(tester.widget<Opacity>(find.byType(Opacity).last).opacity, 0.22);
    });
  });
}
