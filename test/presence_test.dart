import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puff/puff.dart';

import 'support/host.dart';

const _unit = PuffMotionPrefs(speed: 1);

Widget _host(Widget child, {PuffMotionPrefs prefs = _unit, bool reduced = false, TextDirection direction = TextDirection.ltr}) =>
    TestApp(prefs: prefs, reduced: reduced, direction: direction, child: child);

PuffPose _layerPose(WidgetTester tester, Finder of) =>
    tester.widget<PuffPoseView>(find.descendant(of: of, matching: find.byType(PuffPoseView)).first).pose;

PuffPose _itemPose(WidgetTester tester, Key key) =>
    tester.widget<PuffPoseView>(find.descendant(of: find.byKey(key), matching: find.byType(PuffPoseView)).first).pose;

PuffPose _wrapperPose(WidgetTester tester, Key key) =>
    tester.widget<PuffPoseView>(find.ancestor(of: find.byKey(key), matching: find.byType(PuffPoseView)).first).pose;

class _Toggle extends StatefulWidget {
  const _Toggle({super.key, required this.builder});

  final Widget Function(bool visible, VoidCallback onExited) builder;

  @override
  State<_Toggle> createState() => _ToggleState();
}

class _ToggleState extends State<_Toggle> {
  bool visible = true;
  int exited = 0;

  void hide() => setState(() => visible = false);

  @override
  Widget build(BuildContext context) => widget.builder(visible, () => exited++);
}

Widget _toast(Key key) => Align(
  alignment: Alignment.topLeft,
  child: _Toggle(
    key: key,
    builder: (visible, onExited) => PuffPresence(
      visible: visible,
      kind: PuffPresenceKind.toast,
      onExited: onExited,
      child: PuffPresenceBuilder(
        builder: (context, clock, child) => Align(
          key: const Key('room'),
          alignment: Alignment.topLeft,
          widthFactor: 1,
          heightFactor: 1 - puffToastCollapse(clock),
          child: child,
        ),
        child: const SizedBox(height: 60, child: Text('Hello')),
      ),
    ),
  ),
);

void main() {
  tearDown(() {
    PuffSharedElements.debugReset();
  });

  test('specs mirror the GSAP presence values', () {
    final modal = PuffPresenceSpecs.modal;
    expect(modal.enterLength, closeTo(0.47, 1e-12));
    expect(modal.exitLength, closeTo(0.24, 1e-12));
    expect(PuffPresenceSpecs.modalParts.amountFor(3), closeTo(0.06, 1e-12));
    expect(PuffPresenceSpecs.modalParts.amountFor(10), 0.12);
    expect(PuffPresenceSpecs.modalParts.startOf(2, 3), closeTo(0.11, 1e-12));
    expect(PuffPresenceSpecs.popover.layer.enter!.from.y, -6);
    expect(PuffPresenceSpecs.popoverUp.layer.enter!.from.y, 6);
    expect(PuffPresenceSpecs.popoverItems.amountFor(4), closeTo(0.06, 1e-12));
    expect(PuffPresenceSpecs.popoverItems.poseAt(16, 20, 0), PuffPose.identity);
    expect(PuffPresenceSpecs.toast.exitWhenOff, isTrue);
    expect(PuffPresenceSpecs.toast.layer.enter!.from.mirrored(true).x, -110);
    expect(PuffPresenceSpecs.panel.layer.exit!.to.applyTo(const PuffPose(y: 3)), const PuffPose(y: 3, opacity: 0.3, xPercent: 110));
  });

  testWidgets('a popover enters, stays mounted through its exit and reports when it is gone', (tester) async {
    final key = GlobalKey<_ToggleState>();
    await tester.pumpWidget(
      _host(
        _Toggle(
          key: key,
          builder: (visible, onExited) =>
              PuffPresence(visible: visible, kind: PuffPresenceKind.popover, onExited: onExited, child: const Text('Menu')),
        ),
      ),
    );
    final presence = find.byType(PuffPresence);
    expect(_layerPose(tester, presence).opacity, 0);
    expect(_layerPose(tester, presence).y, -6);
    await tester.pump(const Duration(milliseconds: 140));
    final half = PuffEase.out.transform(0.5);
    expect(_layerPose(tester, presence).opacity, closeTo(half, 0.02));
    await tester.pumpAndSettle();
    expect(_layerPose(tester, presence), PuffPose.identity);

    key.currentState!.hide();
    await tester.pump();
    expect(find.text('Menu'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 75));
    expect(_layerPose(tester, presence).opacity, closeTo(1 - PuffEase.easeIn.transform(0.5), 0.03));
    expect(key.currentState!.exited, 0);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(find.text('Menu'), findsNothing);
    expect(key.currentState!.exited, 1);
  });

  testWidgets('an exit that interrupts the enter starts from the current pose', (tester) async {
    final key = GlobalKey<_ToggleState>();
    await tester.pumpWidget(
      _host(
        _Toggle(
          key: key,
          builder: (visible, onExited) => PuffPresence(visible: visible, kind: PuffPresenceKind.tooltip, child: const Text('Tip')),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    final before = _layerPose(tester, find.byType(PuffPresence)).scale;
    expect(before, closeTo(0.78 + 0.22 * PuffEase.pop.transform(0.3125), 0.02));
    key.currentState!.hide();
    await tester.pump();
    expect(_layerPose(tester, find.byType(PuffPresence)).scale, closeTo(before, 0.02));
    await tester.pumpAndSettle();
    expect(find.text('Tip'), findsNothing);
  });

  testWidgets('motion off skips presence enter and exit', (tester) async {
    final key = GlobalKey<_ToggleState>();
    await tester.pumpWidget(
      _host(
        _Toggle(
          key: key,
          builder: (visible, onExited) =>
              PuffPresence(visible: visible, kind: PuffPresenceKind.modal, onExited: onExited, child: const Text('Body')),
        ),
        reduced: true,
      ),
    );
    expect(_layerPose(tester, find.byType(PuffPresence)), PuffPose.identity);
    key.currentState!.hide();
    await tester.pump();
    await tester.pump();
    expect(find.text('Body'), findsNothing);
    expect(key.currentState!.exited, 1);
  });

  testWidgets('cascade items stagger by registration order and mirror in RTL', (tester) async {
    const keys = [Key('a'), Key('b'), Key('c')];
    await tester.pumpWidget(
      _host(
        PuffPresence(
          visible: true,
          kind: PuffPresenceKind.popover,
          child: Column(
            children: [
              for (final key in keys) PuffCascadeItem(key: key, role: PuffCascadeRole.menuItem, child: const SizedBox(height: 10)),
            ],
          ),
        ),
        direction: TextDirection.rtl,
      ),
    );
    expect(_itemPose(tester, keys[0]).x, 6);
    await tester.pump(const Duration(milliseconds: 64));
    expect(_itemPose(tester, keys[0]).opacity, greaterThan(_itemPose(tester, keys[1]).opacity));
    expect(_itemPose(tester, keys[1]).opacity, greaterThan(0));
    expect(_itemPose(tester, keys[2]).opacity, 0);
    await tester.pumpAndSettle();
    expect(_itemPose(tester, keys[2]), PuffPose.identity);
  });

  testWidgets('modal route animates overlay and panel, and closes logically on pop', (tester) async {
    late BuildContext host;
    await tester.pumpWidget(
      _host(
        Builder(
          builder: (context) {
            host = context;
            return const SizedBox.expand();
          },
        ),
      ),
    );
    showPuffModal<void>(
      host,
      (context) => PuffModalFrame(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            puffModalPart(const Text('Title')),
            puffModalPart(const Text('Body')),
            puffModalPart(const SizedBox(key: Key('footer'), width: 40, height: 20)),
          ],
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final panel = find.byType(PuffPresenceLayerView);
    final overlay = _layerPose(tester, panel.first);
    expect(overlay.opacity, closeTo(PuffEase.soft.transform(0.5), 0.03));
    final dialog = _layerPose(tester, panel.last);
    expect(dialog.y, closeTo(18 * (1 - PuffEase.out.transform(100 / 360)), 0.3));
    expect(_wrapperPose(tester, const Key('footer')).y, greaterThan(0));
    await tester.pumpAndSettle();

    Navigator.of(host).pop();
    await tester.pump();
    expect(find.text('Body'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 120));
    expect(_layerPose(tester, panel.first).opacity, closeTo(1 - GsapEase('power2.out').transform(0.1 / 0.22), 0.03));
    await tester.pumpAndSettle();
    expect(find.text('Body'), findsNothing);
  });

  testWidgets('toasts slide in and collapse out', (tester) async {
    final key = GlobalKey<_ToggleState>();
    await tester.pumpWidget(_host(_toast(key)));
    final presence = find.byType(PuffPresence);
    double room() => tester.getSize(find.byKey(const Key('room'))).height;
    expect(_layerPose(tester, presence), const PuffPose(opacity: 0, x: 110, scale: 0.8, rotation: 8));
    await tester.pumpAndSettle();
    expect(room(), 60);
    key.currentState!.hide();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final collapse = GsapEase('power3.in').transform(300 / 450);
    expect(room(), closeTo(60 * (1 - collapse), 0.5));
    expect(_layerPose(tester, presence).x, closeTo(80 * collapse, 0.5));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    expect(find.text('Hello'), findsNothing);
  });

  testWidgets('toast leave still runs when motion is off', (tester) async {
    final key = GlobalKey<_ToggleState>();
    await tester.pumpWidget(_host(_toast(key), reduced: true));
    expect(_layerPose(tester, find.byType(PuffPresence)), PuffPose.identity);
    key.currentState!.hide();
    await tester.pump();
    expect(find.text('Hello'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 12));
    await tester.pump();
    expect(find.text('Hello'), findsNothing);
  });

  testWidgets('shared element flips from the rect measured on pointer down', (tester) async {
    const tag = 'pill';
    var left = 0.0;
    late StateSetter update;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return Stack(
              children: [
                Positioned(
                  left: left,
                  top: 100,
                  width: 80,
                  height: 30,
                  child: PuffShared(
                    key: ValueKey(left),
                    tag: tag,
                    child: const SizedBox.expand(key: Key('pill')),
                  ),
                ),
                Positioned(
                  left: 0,
                  top: 300,
                  child: PuffSharedIcon(
                    tag: tag,
                    child: const SizedBox(key: Key('icon'), width: 10, height: 10),
                  ),
                ),
                Positioned(
                  left: 400,
                  top: 400,
                  child: TestPressable(onPressed: () {}, child: const Text('Go')),
                ),
              ],
            );
          },
        ),
      ),
    );
    await tester.tap(find.text('Go'));
    update(() => left = 200);
    await tester.pump();
    expect(tester.getTopLeft(find.byKey(const Key('pill'))).dx, closeTo(0, 0.5));
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 300));
    final dx = tester.getTopLeft(find.byKey(const Key('pill'))).dx;
    expect(dx, closeTo(200 * PuffEase.out.transform(300 / 600), 6));
    expect(_wrapperPose(tester, const Key('icon')).scale, isNot(1));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byKey(const Key('pill'))).dx, 200);
    expect(PuffSharedElements.rectOf(tag)!.left, 200);
  });

  testWidgets('disclosure staggers its items when opened from closed', (tester) async {
    const keys = [Key('one'), Key('two')];
    var open = false;
    late StateSetter update;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return PuffDisclosure(
              open: open,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [for (final key in keys) PuffDisclosureItem(key: key, child: const SizedBox(height: 20))],
              ),
            );
          },
        ),
      ),
    );
    update(() => open = true);
    await tester.pump();
    expect(_itemPose(tester, keys[0]).y, -6);
    await tester.pump(const Duration(milliseconds: 100));
    expect(_itemPose(tester, keys[0]).opacity, greaterThan(_itemPose(tester, keys[1]).opacity));
    await tester.pumpAndSettle();
    expect(_itemPose(tester, keys[1]), PuffPose.identity);
  });

  testWidgets('image fade waits for the first frame and skips cached images', (tester) async {
    Widget build(int? frame, {bool cached = false}) => _host(
      PuffImageFadeIn(
        frame: frame,
        cached: cached,
        child: const SizedBox(key: Key('img'), width: 10, height: 10),
      ),
    );
    await tester.pumpWidget(build(null));
    expect(_wrapperPose(tester, const Key('img')).opacity, 0);
    await tester.pumpWidget(build(0));
    await tester.pump(const Duration(milliseconds: 350));
    final pose = tester.widget<PuffPoseView>(find.byType(PuffPoseView)).pose;
    expect(pose.opacity, closeTo(PuffEase.out.transform(0.5), 0.02));
    expect(pose.blur, closeTo(8 * (1 - PuffEase.out.transform(0.5)), 0.2));
    await tester.pumpWidget(_host(const SizedBox()));
    await tester.pumpWidget(build(0, cached: true));
    expect(tester.widget<PuffPoseView>(find.byType(PuffPoseView)).pose, PuffPose.identity);
  });
}
