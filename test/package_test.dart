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
}
