import 'package:flutter/widgets.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puff/puff.dart';

import 'support/host.dart';

const _speed1 = PuffMotionPrefs(speed: 1);

Widget _host(Widget child, {PuffMotionPrefs prefs = _speed1, bool reduced = false, TextDirection direction = TextDirection.ltr}) =>
    TestApp(prefs: prefs, reduced: reduced, direction: direction, child: child);

Widget _shell({int buttons = 35, int parts = 2, Object? replay, VoidCallback? onDone}) {
  return PuffShellIntro(
    replay: replay,
    onDone: onDone,
    child: Column(
      children: [
        PuffIntroTitleBar(
          child: SizedBox(
            key: const ValueKey('titlebar'),
            height: 32,
            child: Row(
              children: [for (var i = 0; i < parts; i++) PuffIntroPart(child: SizedBox(key: ValueKey('part$i'), width: 40))],
            ),
          ),
        ),
        Expanded(
          child: Row(
            children: [
              PuffIntroSidebar(
                child: SizedBox(
                  key: const ValueKey('sidebar'),
                  width: 120,
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        for (var i = 0; i < buttons; i++)
                          TestPressable(
                            onPressed: () {},
                            child: SizedBox(key: ValueKey('button$i'), width: 100, height: 10),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

PuffPoseTransition? _transitionAbove(WidgetTester tester, String key) {
  final finder = find.ancestor(
    of: find.byKey(ValueKey(key), skipOffstage: false),
    matching: find.byType(PuffPoseTransition, skipOffstage: false),
  );
  if (finder.evaluate().isEmpty) {
    return null;
  }
  return tester.widget<PuffPoseTransition>(finder.first);
}

double _value(WidgetTester tester, String key) {
  final transition = _transitionAbove(tester, key)!;
  return (transition.listenable as Animation<double>).value;
}

void main() {
  setUp(() {
    PuffLiveReveal.reset();
  });

  test('timing matches the GSAP timeline', () {
    expect(PuffShellIntroTiming.titleBar.startAt(0), 0.15);
    expect(PuffShellIntroTiming.titleBar.endAt(0), closeTo(0.95, 1e-12));
    expect(PuffShellIntroTiming.part.startAt(2), closeTo(0.42, 1e-12));
    expect(PuffShellIntroTiming.sidebar.startAt(0), closeTo(0.2, 1e-12));
    expect(PuffShellIntroTiming.sidebar.endAt(0), closeTo(1.1, 1e-12));
    expect(PuffShellIntroTiming.item.startAt(29), closeTo(1.22, 1e-12));
    expect(PuffShellIntroTiming.item.from, const PuffPose(x: -20, opacity: 0));
    expect(PuffShellIntroTiming.maxItems, 30);
  });

  testWidgets('title bar, parts, sidebar and the first 30 sidebar buttons register and play in order', (tester) async {
    var done = 0;
    await tester.pumpWidget(_host(_shell(onDone: () => done += 1)));
    final state = tester.state<PuffShellIntroState>(find.byType(PuffShellIntro));
    expect(state.count(PuffIntroRole.titleBar), 1);
    expect(state.count(PuffIntroRole.part), 2);
    expect(state.count(PuffIntroRole.sidebar), 1);
    expect(state.count(PuffIntroRole.item), 30);
    expect(_transitionAbove(tester, 'button29'), isNotNull);
    expect(_transitionAbove(tester, 'titlebar')!.from, const PuffPose(y: -40, opacity: 0));
    expect(_value(tester, 'titlebar'), 0);
    expect(PuffLiveReveal.live, isFalse);

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(_value(tester, 'titlebar'), 0);
    await tester.pump(const Duration(milliseconds: 400));
    expect(_value(tester, 'titlebar'), greaterThan(0.5));
    expect(_value(tester, 'button0'), greaterThan(0));
    expect(_value(tester, 'button20'), 0);
    await tester.pump(const Duration(seconds: 2));
    expect(done, 1);
    expect(PuffLiveReveal.live, isTrue);
    expect(state.done, isTrue);
    expect(_value(tester, 'button29'), 1);
  });

  testWidgets('parts animate inside the title bar, which is itself animating', (tester) async {
    await tester.pumpWidget(_host(_shell(parts: 3)));
    final part = find.ancestor(of: find.byKey(const ValueKey('part1')), matching: find.byType(PuffPoseTransition));
    expect(part, findsNWidgets(2));
    expect(tester.widget<PuffPoseTransition>(part.first).from, const PuffPose(y: -14, opacity: 0));
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('sidebar slides from the end side in RTL', (tester) async {
    await tester.pumpWidget(_host(_shell(), direction: TextDirection.rtl));
    expect(_transitionAbove(tester, 'sidebar')!.from, const PuffPose(x: 60, opacity: 0));
    expect(_transitionAbove(tester, 'button0')!.from.x, 20);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('motion off only enables live reveal', (tester) async {
    var done = 0;
    await tester.pumpWidget(_host(_shell(onDone: () => done += 1), reduced: true));
    expect(PuffLiveReveal.live, isTrue);
    expect(done, 1);
    expect(_transitionAbove(tester, 'titlebar'), isNull);
    expect(_transitionAbove(tester, 'button0'), isNull);
  });

  testWidgets('disposing a running intro still enables live reveal', (tester) async {
    await tester.pumpWidget(_host(_shell()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(PuffLiveReveal.live, isFalse);
    await tester.pumpWidget(_host(const SizedBox()));
    expect(PuffLiveReveal.live, isTrue);
  });

  testWidgets('replay runs the intro again', (tester) async {
    await tester.pumpWidget(_host(_shell(replay: 0)));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    expect(_value(tester, 'titlebar'), 1);
    await tester.pumpWidget(_host(_shell(replay: 1)));
    expect(_value(tester, 'titlebar'), 0);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(_value(tester, 'titlebar'), greaterThan(0));
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(_value(tester, 'titlebar'), 1);
  });

  testWidgets('pressables outside a sidebar do not register', (tester) async {
    await tester.pumpWidget(
      _host(
        PuffShellIntro(
          child: PuffIntroTitleBar(
            child: TestPressable(onPressed: () {}, child: const SizedBox(width: 10, height: 10)),
          ),
        ),
      ),
    );
    final state = tester.state<PuffShellIntroState>(find.byType(PuffShellIntro));
    expect(state.count(PuffIntroRole.item), 0);
    await tester.pump(const Duration(seconds: 3));
  });

  test('ring pulse frames', () {
    expect(puffRingFrame(-1, 0, 8), isNull);
    final start = puffRingFrame(0, 0, 8)!;
    expect(start.inset, 0);
    expect(start.radius, 8);
    expect(start.opacity, closeTo(0.75, 1e-9));
    final waiting = puffRingFrame(1, 1, 8)!;
    expect(waiting.opacity, closeTo(0.75, 1e-9));
    expect(waiting.inset, 0);
    final mid = puffRingFrame(1.2, 0, 8)!;
    expect(mid.inset, closeTo(-14 * PuffRingPulseTiming.ease.transform(0.5), 1e-9));
    expect(puffRingFrame(2.4, 0, 8)!.opacity, closeTo(0.75, 1e-9));
    expect(puffRingFrame(3.6, 1, 8)!.opacity, closeTo(0.75, 1e-9));
    expect(puffRingFrame(2.3999, 0, 8)!.opacity, lessThan(0.01));
    // With a cycle limit each ring stops after its own last pulse instead of starting another.
    expect(puffRingFrame(7.1, 0, 8, cycles: 3), isNotNull);
    expect(puffRingFrame(7.3, 0, 8, cycles: 3), isNull);
    expect(puffRingFrame(8.3, 1, 8, cycles: 3), isNotNull);
  });

  test('magnet pull stays within the margin', () {
    const anchor = Rect.fromLTWH(100, 100, 100, 40);
    expect(puffMagnetTarget(anchor, const Offset(150, 120)), Offset.zero);
    expect(puffMagnetTarget(anchor, const Offset(220, 120)), const Offset(70 * 0.3, 0));
    expect(puffMagnetTarget(anchor, const Offset(229, 120)), Offset.zero);
    expect(puffMagnetTarget(anchor, const Offset(150, 160)), Offset(0, 40 * 0.3));
  });

  testWidgets('welcome intro timeline layout', (tester) async {
    await tester.pumpWidget(_host(const _TimelineProbe()));
    final probe = tester.state<_TimelineProbeState>(find.byType(_TimelineProbe));
    expect(probe.intro.ringsAt, closeTo(1.95, 1e-12));
    expect(probe.intro.letters, hasLength(8));
    expect(PuffWelcomeIntroPoses.cta, const PuffPose(opacity: 0, scale: 0.85, y: 12));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1950));
    await tester.pump(const Duration(milliseconds: 20));
    await tester.idle();
    expect(probe.intro.cta.value, 1);
    expect(probe.done, isTrue);
  });

  testWidgets('ring pulse ticks only while running and motion is on', (tester) async {
    await tester.pumpWidget(_host(const PuffRingPulse(color: Color(0xFF00FF00), child: SizedBox(width: 80, height: 30))));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpWidget(_host(const PuffRingPulse(color: Color(0xFF00FF00), running: false, child: SizedBox(width: 80, height: 30))));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pumpWidget(_host(const PuffRingPulse(color: Color(0xFF00FF00), child: SizedBox(width: 80, height: 30)), reduced: true));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('ring pulse with a cycle limit stops ticking after its last ring finishes', (tester) async {
    await tester.pumpWidget(_host(const PuffRingPulse(color: Color(0xFF00FF00), cycles: 3, child: SizedBox(width: 80, height: 30))));
    // Two rings, the second starts `each` later: the last pulse ends at each + 3 * duration.
    const end = PuffRingPulseTiming.each + 3 * PuffRingPulseTiming.duration;
    await tester.pump();
    await tester.pump(Duration(milliseconds: (end * 1000).round() - 200));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('magnet follows the pointer and releases on exit', (tester) async {
    await tester.pumpWidget(
      _host(
        Center(
          child: SizedBox(
            width: 400,
            height: 300,
            child: PuffMagneticArea(
              child: Center(
                child: PuffMagnet(
                  child: Container(key: const ValueKey('cta'), width: 100, height: 40, color: const Color(0xFF0000FF)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final center = tester.getCenter(find.byKey(const ValueKey('cta')));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: center);
    await mouse.moveTo(center + const Offset(60, 0));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(tester.getCenter(find.byKey(const ValueKey('cta'))).dx, closeTo(center.dx + 18, 0.5));
    await mouse.moveTo(center + const Offset(150, 0));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(tester.getCenter(find.byKey(const ValueKey('cta'))).dx, closeTo(center.dx, 0.5));
    await mouse.removePointer();
  });

  testWidgets('letter rise hides letters first and runs only with motion', (tester) async {
    const style = TextStyle(fontSize: 20);
    await tester.pumpWidget(_host(const PuffLetterRise(text: 'Godot', style: style)));
    expect(find.byType(PuffPoseTransition), findsNWidgets(5));
    final first = tester.widget<PuffPoseTransition>(find.byType(PuffPoseTransition).first);
    expect(first.from, puffLetterFrom);
    expect(first.origin, Alignment.bottomCenter);
    expect((first.listenable as Animation<double>).value, 0);
    await tester.pump(const Duration(seconds: 2));
    expect((first.listenable as Animation<double>).value, 1);
    await tester.pumpWidget(_host(const PuffLetterRise(key: ValueKey('off'), text: 'Godot', style: style), reduced: true));
    final off = tester.widget<PuffPoseTransition>(find.byType(PuffPoseTransition).first);
    expect((off.listenable as Animation<double>).value, 1);
  });
}

class _TimelineProbe extends StatefulWidget {
  const _TimelineProbe();

  @override
  State<_TimelineProbe> createState() => _TimelineProbeState();
}

class _TimelineProbeState extends State<_TimelineProbe> with SingleTickerProviderStateMixin {
  late final PuffWelcomeIntroTimeline intro = PuffWelcomeIntroTimeline(vsync: this, letters: 8);
  bool done = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    intro.play(PuffMotion.of(context)).then((_) => done = true);
  }

  @override
  void dispose() {
    intro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox();
}
