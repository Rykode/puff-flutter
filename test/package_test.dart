import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puff/puff.dart';

import 'support/host.dart';

Iterable<String> _importsOf(File file) =>
    RegExp(r'''^(?:import|export)\s+['"]([^'"]+)['"]''', multiLine: true).allMatches(file.readAsStringSync()).map((m) => m.group(1)!);

class _Parent extends ScrollBehavior {
  const _Parent();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) => const NeverScrollableScrollPhysics();

  @override
  TargetPlatform getPlatform(BuildContext context) => TargetPlatform.iOS;
}

double _turn(WidgetTester tester) => tester
    .widget<Transform>(find.ancestor(of: find.byKey(const Key('icon')), matching: find.byType(Transform)).first)
    .transform
    .entry(1, 0);

void main() {
  test('nothing in the package needs a design system', () {
    for (final file in Directory('lib').listSync(recursive: true).whereType<File>()) {
      for (final name in _importsOf(file)) {
        expect(name, isNot(matches(r'material|cupertino')), reason: file.path);
      }
    }
  });

  test('the settings need no Flutter', () {
    final seen = <String>{};
    void walk(File file) {
      if (!seen.add(file.absolute.uri.normalizePath().path)) {
        return;
      }
      for (final name in _importsOf(file)) {
        expect(name, isNot(startsWith('package:')), reason: file.path);
        expect(name, isNot('dart:ui'), reason: file.path);
        if (!name.startsWith('dart:')) {
          walk(File.fromUri(file.absolute.uri.resolve(name)));
        }
      }
    }

    walk(File('lib/prefs.dart'));
    expect(seen, hasLength(2));
  });

  testWidgets('the scroll behaviour keeps the answers of the one it wraps', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      TestApp(
        child: Builder(
          builder: (c) {
            context = c;
            return const SizedBox();
          },
        ),
      ),
    );
    const behavior = PuffScrollBehavior(parent: _Parent());
    for (final ScrollBehavior b in [behavior, behavior.copyWith(scrollbars: false)]) {
      expect(b.getScrollPhysics(context), isA<NeverScrollableScrollPhysics>());
      expect(b.getPlatform(context), TargetPlatform.iOS);
    }
  });

  testWidgets('an icon plays as the pointer comes onto its button, and ends at rest', (tester) async {
    Widget build({bool reduced = false, Object? replay}) => TestApp(
      reduced: reduced,
      child: Center(
        child: PuffIconPlay(
          child: SizedBox(
            width: 200,
            height: 40,
            child: Center(
              child: PuffPlayingIcon(
                motion: PuffIconAnimation.turnQuarter,
                replay: replay,
                child: const SizedBox(key: Key('icon'), width: 16, height: 16),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(build());
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.byType(PuffIconPlay)) - const Offset(90, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 210));
    expect(_turn(tester), closeTo(0.7071, 0.03));
    await tester.pump(const Duration(milliseconds: 220));
    expect(_turn(tester), 0);

    await tester.pumpWidget(build(replay: 1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 210));
    expect(_turn(tester), isNot(0));
    await tester.pumpAndSettle();

    await tester.pumpWidget(build(replay: 2, reduced: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(_turn(tester), 0);
  });

  testWidgets('a click on the dimming is the owner\'s to answer', (tester) async {
    late BuildContext host;
    await tester.pumpWidget(
      TestApp(
        child: Builder(
          builder: (c) {
            host = c;
            return const SizedBox();
          },
        ),
      ),
    );
    var clicks = 0;
    showPuffModal<void>(
      host,
      (context) => PuffModalFrame(
        onDismiss: () => clicks++,
        child: const SizedBox(key: Key('box'), width: 100, height: 100),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(5, 5));
    expect(clicks, 1);
    expect(find.byKey(const Key('box')), findsOneWidget);
  });

  testWidgets('a fold says when it has shut, and not when it is opened again on the way', (tester) async {
    var closed = 0;
    Widget build(bool open) => TestApp(
      child: PuffDisclosure(open: open, onClosed: () => closed++, child: const SizedBox(height: 40)),
    );
    await tester.pumpWidget(build(true));
    await tester.pumpWidget(build(false));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpWidget(build(true));
    await tester.pumpAndSettle();
    expect(closed, 0);
    await tester.pumpWidget(build(false));
    await tester.pumpAndSettle();
    expect(closed, 1);
  });

  testWidgets('an owner that knows where the pointer is can say so', (tester) async {
    Widget build(bool over) => TestApp(
      child: PuffIconPlay(
        over: over,
        child: const PuffPlayingIcon(
          motion: PuffIconAnimation.turnQuarter,
          child: SizedBox(key: Key('icon'), width: 16, height: 16),
        ),
      ),
    );
    await tester.pumpWidget(build(false));
    await tester.pumpWidget(build(true));
    await tester.pump(const Duration(milliseconds: 210));
    expect(_turn(tester), isNot(0));
    await tester.pumpAndSettle();
  });

  testWidgets('a press whose widget is gone before the pointer comes up ends quietly', (tester) async {
    await tester.pumpWidget(const TestApp(child: PuffPressMotion(child: SizedBox(width: 100, height: 40))));
    final press = await tester.startGesture(tester.getCenter(find.byType(PuffPressMotion)));
    await tester.pump();
    await tester.pumpWidget(const TestApp(child: SizedBox()));
    await press.up();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a click lands while the wheel is still gliding', (tester) async {
    final scroll = PuffSmoothScrollController();
    addTearDown(scroll.dispose);
    var taps = 0;
    await tester.pumpWidget(
      TestApp(
        child: ListView(
          controller: scroll,
          children: [
            for (var i = 0; i < 40; i++)
              GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => taps++, child: const SizedBox(height: 60)),
          ],
        ),
      ),
    );
    final at = tester.getCenter(find.byType(ListView));
    final mouse = TestPointer(1, PointerDeviceKind.mouse)..hover(at);
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, 100)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(scroll.offset, inExclusiveRange(0, 100));
    await tester.tapAt(at);
    expect(taps, 1);
    await tester.pumpAndSettle();
  });

  testWidgets('what is round an icon or its button still gets the click', (tester) async {
    var got = 0;
    await tester.pumpWidget(
      TestApp(
        child: GestureDetector(
          onSecondaryTapUp: (_) => got++,
          child: const PuffMagneticArea(
            child: PuffIconPlay(
              child: PuffPlayingIcon(
                child: ColoredBox(color: Color(0xFF808080), child: SizedBox.square(dimension: 40)),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(PuffPlayingIcon), buttons: kSecondaryButton);
    expect(got, 1);
  });

  testWidgets('a finger that scrolls lets go of what it pressed, a mouse does not', (tester) async {
    await tester.pumpWidget(const TestApp(child: PuffPressMotion(child: SizedBox(width: 100, height: 40))));
    final state = tester.state<PuffPressMotionState>(find.byType(PuffPressMotion));
    for (final (kind, rest) in [(PointerDeviceKind.touch, true), (PointerDeviceKind.mouse, false)]) {
      final press = await tester.startGesture(tester.getCenter(find.byType(PuffPressMotion)), kind: kind);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(state.scale, lessThan(1));
      await press.moveBy(const Offset(0, 40));
      expect(state.rippleCount, rest ? 0 : 1);
      await tester.pumpAndSettle();
      expect(state.scale == 1, rest);
      await press.up();
      await tester.pumpAndSettle();
    }
  });
}
