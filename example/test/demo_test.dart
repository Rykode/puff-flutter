import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puff/puff.dart';
import 'package:puff_example/main.dart';

void main() {
  for (final size in [const Size(1300, 900), const Size(390, 800)]) {
    testWidgets('every section builds at ${size.width.toInt()} wide', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const DemoApp());
      await tester.pump(const Duration(seconds: 2));
      for (final label in ['Open the menu', 'Unfold', 'Say something', '+250', 'Open the panel', 'Open the dialog']) {
        await tester.ensureVisible(find.text(label));
        await tester.pump(const Duration(seconds: 1));
        await tester.tap(find.text(label));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull, reason: label);
      }
      expect(find.text('Delete this note?'), findsOneWidget);
      expect(find.byType(PuffModalFrame), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(PuffModalFrame), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
