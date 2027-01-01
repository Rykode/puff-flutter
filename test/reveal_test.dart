import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puff/puff.dart';

import 'support/host.dart';

const _speed1 = PuffMotionPrefs(speed: 1);

Widget _host(Widget child, {PuffMotionPrefs prefs = _speed1, bool reduced = false}) => TestApp(
  prefs: prefs,
  reduced: reduced,
  child: Align(alignment: Alignment.topLeft, child: child),
);

Widget _box(int i, {double height = 40}) => SizedBox(key: ValueKey('box$i'), width: 200, height: height);

Finder _item(int i) =>
    find.ancestor(of: find.byKey(ValueKey('box$i'), skipOffstage: false), matching: find.byType(PuffReveal, skipOffstage: false));

bool _hidden(WidgetTester tester, int i) => find
    .descendant(
      of: _item(i),
      matching: find.byWidgetPredicate((w) => w is Opacity && w.opacity == 0, skipOffstage: false),
      skipOffstage: false,
    )
    .evaluate()
    .isNotEmpty;

bool _playing(WidgetTester tester, int i) => find
    .descendant(of: _item(i), matching: find.byType(PuffPoseTransition, skipOffstage: false), skipOffstage: false)
    .evaluate()
    .isNotEmpty;

bool _settled(WidgetTester tester, int i) => !_hidden(tester, i) && !_playing(tester, i);

PuffPose _from(WidgetTester tester, int i) => tester
    .widget<PuffPoseTransition>(
      find.descendant(of: _item(i), matching: find.byType(PuffPoseTransition, skipOffstage: false), skipOffstage: false),
    )
    .from;

void main() {
  setUp(PuffLiveReveal.reset);

  group('spec', () {
    test('slide entrance moves, scales and blurs', () {
      final spec = puffRevealSpec();
      expect(spec.from, const PuffPose(opacity: 0, y: 26, scale: 0.96, blur: 4));
      expect(spec.duration, 0.75);
      expect(spec.ease, PuffEase.out);
      expect(puffRevealSpec(fromScroll: true).from.y, 40);
      expect(puffRevealSpec(blur: false).from.blur, 0);
      expect(puffRevealSpec(blurAllowed: false).from.blur, 0);
    });

    test('tiles pop with a relative rotation', () {
      final spec = puffRevealSpec(kind: PuffRevealKind.tile);
      expect(spec.from, const PuffPose(opacity: 0, scale: 0.3, rotation: -16));
      expect(spec.duration, 0.85);
      expect(spec.ease, PuffEase.pop);
    });

    test('headings clip up on slide, otherwise scale', () {
      expect(puffRevealSpec(kind: PuffRevealKind.heading).from, const PuffPose(opacity: 0, y: 20, clipBottom: 1));
      expect(puffRevealSpec(kind: PuffRevealKind.heading, entrance: PuffViewEntrance.scale).from, const PuffPose(opacity: 0, scale: 0.96));
    });

    test('scale entrance springs, fade entrance only fades', () {
      final scale = puffRevealSpec(entrance: PuffViewEntrance.scale);
      expect(scale.from, const PuffPose(opacity: 0, scale: 0.92));
      expect(scale.ease, PuffEase.spring);
      expect(puffRevealSpec(entrance: PuffViewEntrance.fade).from, const PuffPose(opacity: 0));
      expect(puffRevealSpec(kind: PuffRevealKind.fade).from, const PuffPose(opacity: 0));
      expect(puffRevealSpec(kind: PuffRevealKind.tile, entrance: PuffViewEntrance.fade).from, const PuffPose(opacity: 0));
    });

    test('own opacity and locked transforms', () {
      expect(puffRevealSpec(ownOpacity: true).from.opacity, 1);
      expect(puffRevealSpec(canTransform: false).from, const PuffPose(opacity: 0));
    });

    test('delays', () {
      expect(puffRevealDelay(0, base: 0.05), 0.05);
      expect(puffRevealDelay(4), closeTo(0.14, 1e-12));
      expect(puffRevealDelay(40, base: 0.05), closeTo(0.85, 1e-12));
      expect(puffScrollRevealDelay(3), closeTo(0.18, 1e-12));
      expect(puffScrollRevealDelay(20), 0.5);
      expect(puffRevealMaxBatch, 120);
      expect(puffRevealBlurLimit, 24);
    });
  });

  testWidgets('view reveal fades the pane and staggers items in the viewport', (tester) async {
    await tester.pumpWidget(
      _host(
        PuffRevealScope(
          child: Column(children: [for (var i = 0; i < 3; i++) PuffReveal(child: _box(i))]),
        ),
      ),
    );
    expect(_hidden(tester, 0), isTrue);
    final pane = tester.widget<FadeTransition>(
      find.descendant(of: find.byType(PuffRevealScope), matching: find.byType(FadeTransition)).first,
    );
    expect(pane.opacity.value, 0);
    await tester.pump();
    expect(_playing(tester, 0), isTrue);
    expect(_from(tester, 0), const PuffPose(opacity: 0, y: 26, scale: 0.96, blur: 4));
    await tester.pump(const Duration(milliseconds: 450));
    expect(pane.opacity.value, 1);
    await tester.pump(const Duration(milliseconds: 400));
    expect(_settled(tester, 0), isTrue);
    expect(_playing(tester, 2), isTrue);
    await tester.pump(const Duration(milliseconds: 100));
    expect(_settled(tester, 2), isTrue);
  });

  testWidgets('items in an app drawn larger all show', (tester) async {
    await tester.pumpWidget(
      _host(
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(size: MediaQuery.sizeOf(context) / 4),
            child: PuffRevealScope(
              child: Column(children: [for (var i = 0; i < 6; i++) PuffReveal(child: _box(i))]),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (var i = 0; i < 6; i++) {
      expect(_hidden(tester, i), isFalse, reason: 'item $i');
    }
  });

  testWidgets('Linux reveals skip the blur', (tester) async {
    await tester.pumpWidget(_host(PuffRevealScope(child: PuffReveal(child: _box(0)))));
    await tester.pump();
    expect(_from(tester, 0), const PuffPose(opacity: 0, y: 26, scale: 0.96));
    await tester.pump(const Duration(seconds: 1));
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('entrance none and motion off show items at once', (tester) async {
    await tester.pumpWidget(
      _host(
        PuffRevealScope(child: PuffReveal(child: _box(0))),
        prefs: _speed1.copyWith(entrance: PuffViewEntrance.none),
      ),
    );
    expect(_settled(tester, 0), isTrue);
    await tester.pumpWidget(
      _host(
        PuffRevealScope(
          key: const ValueKey('b'),
          child: PuffReveal(child: _box(0)),
        ),
        reduced: true,
      ),
    );
    await tester.pump();
    expect(_settled(tester, 0), isTrue);
  });

  testWidgets('off-screen items wait for scroll and then reveal from scroll', (tester) async {
    final controller = ScrollController();
    await tester.pumpWidget(
      _host(
        SizedBox(
          height: 200,
          width: 200,
          child: PuffRevealScope(
            child: ListView(
              controller: controller,
              children: [for (var i = 0; i < 6; i++) PuffReveal(child: _box(i, height: 100))],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(_playing(tester, 0), isTrue);
    expect(_playing(tester, 1), isTrue);
    expect(_hidden(tester, 2), isTrue);
    await tester.pump(const Duration(seconds: 2));
    expect(_settled(tester, 0), isTrue);
    expect(_hidden(tester, 2), isTrue);
    controller.jumpTo(150);
    await tester.pump();
    await tester.pump();
    expect(_playing(tester, 2), isTrue);
    expect(_from(tester, 2).y, 40);
    await tester.pump(const Duration(seconds: 2));
    expect(_settled(tester, 2), isTrue);
  });

  testWidgets('without scroll reveal off-screen items are shown, and turning it off flushes', (tester) async {
    Widget build(PuffMotionPrefs prefs) => _host(
      SizedBox(
        height: 200,
        width: 200,
        child: PuffRevealScope(
          child: ListView(children: [for (var i = 0; i < 6; i++) PuffReveal(child: _box(i, height: 100))]),
        ),
      ),
      prefs: prefs,
    );
    await tester.pumpWidget(build(_speed1));
    await tester.pump();
    expect(_hidden(tester, 2), isTrue);
    await tester.pumpWidget(build(_speed1.copyWith(scrollReveal: false)));
    await tester.pump();
    expect(_settled(tester, 2), isTrue);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('scroll reveal off from the start leaves off-screen items untouched', (tester) async {
    await tester.pumpWidget(
      _host(
        SizedBox(
          height: 200,
          width: 200,
          child: PuffRevealScope(
            child: ListView(children: [for (var i = 0; i < 6; i++) PuffReveal(child: _box(i, height: 100))]),
          ),
        ),
        prefs: _speed1.copyWith(scrollReveal: false),
      ),
    );
    await tester.pump();
    expect(_playing(tester, 0), isTrue);
    expect(_settled(tester, 2), isTrue);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('more group items than the threshold do not animate', (tester) async {
    await tester.pumpWidget(
      _host(
        PuffRevealScope(
          child: Column(
            children: [
              for (var i = 0; i < 3; i++) PuffReveal(groupId: 'p$i', child: _box(i, height: 20)),
              PuffRevealGroup(
                id: 'p0',
                child: PuffReveal(child: _box(3, height: 20)),
              ),
              PuffReveal(child: _box(4, height: 20)),
            ],
          ),
        ),
        prefs: _speed1.copyWith(threshold: 2),
      ),
    );
    await tester.pump();
    expect(_settled(tester, 0), isTrue);
    expect(_settled(tester, 3), isTrue);
    expect(_playing(tester, 4), isTrue);
    await tester.pump(const Duration(seconds: 2));

    await tester.pumpWidget(
      _host(
        PuffRevealScope(
          key: const ValueKey('under'),
          child: Column(
            children: [for (var i = 0; i < 3; i++) PuffReveal(groupId: 'p${i % 2}', child: _box(i, height: 20))],
          ),
        ),
        prefs: _speed1.copyWith(threshold: 2),
      ),
    );
    await tester.pump();
    expect(_playing(tester, 0), isTrue);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('items with their own opacity keep it', (tester) async {
    await tester.pumpWidget(_host(PuffRevealScope(child: PuffReveal(ownOpacity: true, child: _box(0)))));
    expect(_hidden(tester, 0), isFalse);
    await tester.pump();
    expect(_from(tester, 0).opacity, 1);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('live reveal animates new items only once enabled and while no pointer is held', (tester) async {
    Widget build(int count) => _host(
      PuffRevealScope(
        child: Column(
          children: [for (var i = 0; i < count; i++) PuffReveal(key: ValueKey(i), child: _box(i, height: 20))],
        ),
      ),
    );
    await tester.pumpWidget(build(1));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpWidget(build(2));
    expect(_settled(tester, 1), isTrue);
    await tester.pump();
    expect(_settled(tester, 1), isTrue);

    PuffLiveReveal.enable();
    await tester.pumpWidget(build(3));
    expect(_hidden(tester, 2), isTrue);
    await tester.pump();
    expect(_playing(tester, 2), isTrue);
    expect(_from(tester, 2).y, 26);
    await tester.pump(const Duration(seconds: 2));

    final gesture = await tester.startGesture(const Offset(600, 500));
    expect(PuffLiveReveal.pointerHeld, isTrue);
    await tester.pumpWidget(build(4));
    await tester.pump();
    expect(_settled(tester, 3), isTrue);
    await gesture.up();
    expect(PuffLiveReveal.pointerHeld, isFalse);
  });

  testWidgets('remounted items with an id are not revealed twice', (tester) async {
    PuffLiveReveal.enable();
    Widget build(bool show) => _host(
      PuffRevealScope(
        child: Column(
          children: [
            PuffReveal(id: 'a', child: _box(0, height: 20)),
            if (show) PuffReveal(id: 'b', child: _box(1, height: 20)),
          ],
        ),
      ),
    );
    await tester.pumpWidget(build(true));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpWidget(build(false));
    await tester.pumpWidget(build(true));
    expect(_settled(tester, 1), isTrue);
    await tester.pump();
    expect(_settled(tester, 1), isTrue);
  });

  testWidgets('replay and activation rerun the view reveal', (tester) async {
    Widget build(bool active, int replay) => _host(
      PuffRevealScope(
        active: active,
        replay: replay,
        child: PuffReveal(child: _box(0)),
      ),
    );
    await tester.pumpWidget(build(false, 0));
    await tester.pump();
    expect(_settled(tester, 0), isTrue);
    await tester.pumpWidget(build(true, 0));
    await tester.pump();
    expect(_playing(tester, 0), isTrue);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpWidget(build(true, 1));
    await tester.pump();
    expect(_playing(tester, 0), isTrue);
    await tester.pump(const Duration(seconds: 2));
    expect(_settled(tester, 0), isTrue);
  });

  testWidgets('child state survives the reveal', (tester) async {
    await tester.pumpWidget(_host(PuffRevealScope(child: PuffReveal(child: const _Counter()))));
    await tester.pump(const Duration(seconds: 2));
    expect(_CounterState.created, 1);
    _CounterState.created = 0;
  });

  testWidgets('skip regions and missing scopes render children directly', (tester) async {
    await tester.pumpWidget(
      _host(
        Column(
          children: [
            PuffReveal(child: _box(0, height: 10)),
            PuffRevealScope(
              child: PuffRevealSkip(child: PuffReveal(child: _box(1, height: 10))),
            ),
          ],
        ),
      ),
    );
    await tester.pump();
    expect(_settled(tester, 0), isTrue);
    expect(_settled(tester, 1), isTrue);
    await tester.pump(const Duration(seconds: 1));
  });
}

class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  static int created = 0;

  @override
  void initState() {
    super.initState();
    created += 1;
  }

  @override
  Widget build(BuildContext context) => const SizedBox(width: 10, height: 10);
}
