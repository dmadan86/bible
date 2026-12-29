import 'package:bible_app/app/app_info.dart';
import 'package:bible_app/app/opening.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  var taps = 0;
  final app = GestureDetector(
    onTap: () => taps++,
    child: const ColoredBox(
      color: Color(0xFFFFFFFF),
      child: Text('Home', textDirection: TextDirection.ltr),
    ),
  );
  setUp(() => taps = 0);

  testWidgets('gives way to the app, which was there all along', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(Opening(child: app));
    expect(find.text('Home'), findsOneWidget);
    expect(find.bySemanticsLabel(appName), findsNothing);
    await tester.pump(const Duration(milliseconds: 10));
    await tester.pump(Opening.length ~/ 2);
    expect(find.text(appName), findsOneWidget);
    await tester.pump(Opening.length);
    await tester.pump();
    expect(find.byType(OpeningPicture), findsNothing);
    await tester.tap(find.text('Home'), warnIfMissed: false);
    expect(taps, 1);
    handle.dispose();
  });

  testWidgets('a tap ends it early, and does nothing else', (tester) async {
    await tester.pumpWidget(Opening(child: app));
    await tester.pump(const Duration(milliseconds: 10));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tapAt(const Offset(200, 200));
    await tester.pump(const Duration(milliseconds: 10));
    await tester.pump(Opening.length * (1 - OpeningPicture.leaving));
    await tester.pump(const Duration(milliseconds: 10));
    expect(find.byType(OpeningPicture), findsNothing);
    expect(taps, 0);
  });

  testWidgets('stays away where less motion is wanted', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(Opening(child: app));
    expect(find.byType(OpeningPicture), findsNothing);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
