import 'package:bible_app/reader/scrolling_text.dart';
import 'package:bible_app/reader/verse_actions.dart';
import 'package:bible_app/reader/verse_block.dart';
import 'package:bible_app/shell/bars.dart';
import 'package:bible_app/shell/navigation_item.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/pump_app.dart';

Finder tab(String name) => find.widgetWithText(NavigationItem, name);

Bars bars(WidgetTester tester) =>
    tester.widget<BarsScope>(find.byType(BarsScope)).bars;

Finder verse(int number) =>
    find.byWidgetPredicate((w) => w is VerseBlock && w.verse.number == number);

void main() {
  Future<void> openReader(WidgetTester tester, {Size size = phone}) async {
    await pumpApp(tester, size: size);
    await tester.tap(tab('Read'));
    await tester.pumpAndSettle();
  }

  Future<void> scroll(WidgetTester tester, double by) async {
    await tester.drag(find.byType(ScrollingText), Offset(0, -by));
    await tester.pumpAndSettle();
  }

  testWidgets('the bars leave while reading on and return on the way back', (
    tester,
  ) async {
    await openReader(tester);
    expect(find.text('KJV').hitTestable(), findsOneWidget);
    await scroll(tester, 400);
    expect(bars(tester).shown.value, 0);
    expect(find.text('KJV').hitTestable(), findsNothing);
    expect(tab('Home').hitTestable(), findsNothing);
    await scroll(tester, -200);
    expect(bars(tester).shown.value, 1);
    expect(find.text('KJV').hitTestable(), findsOneWidget);
    await tester.tap(tab('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Psalms for the night'), findsOneWidget);
  });

  testWidgets('the text moves exactly with the finger while the bars leave', (
    tester,
  ) async {
    await openReader(tester);
    final gesture = await tester.startGesture(const Offset(200, 500));
    await gesture.moveBy(const Offset(0, -20));
    await tester.pump();
    final before = tester.getTopLeft(verse(4).first).dy;
    await gesture.moveBy(const Offset(0, -40));
    await tester.pump();
    expect(bars(tester).shown.value, inExclusiveRange(0, 1));
    expect(tester.getTopLeft(verse(4).first).dy, moreOrLessEquals(before - 40));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(bars(tester).shown.value, anyOf(0, 1));
  });

  testWidgets('the text does not stop for a frame when the finger lifts', (
    tester,
  ) async {
    await openReader(tester);
    const frame = Duration(microseconds: 16667);
    const step = 25.0;
    final position = tester
        .stateList<ScrollableState>(
          find.descendant(
            of: find.byType(ScrollingText),
            matching: find.byType(Scrollable),
          ),
        )
        .first
        .position;
    var last = position.pixels;
    Future<double> moved() async {
      await tester.pump(frame);
      final by = position.pixels - last;
      last = position.pixels;
      return by;
    }

    final gesture = await tester.startGesture(const Offset(200, 600));
    var time = Duration.zero;
    for (var i = 0; i < 8; i++) {
      time += frame;
      await gesture.moveBy(const Offset(0, -step), timeStamp: time);
      await moved();
    }
    await gesture.up(timeStamp: time);
    // Slower from frame to frame, with no gap and no jump, also while new
    // verses come in.
    var before = step + 1;
    for (var i = 0; i < 30; i++) {
      final by = await moved();
      expect(by, inExclusiveRange(before - 3, before), reason: 'frame $i');
      before = by;
    }
    await tester.pumpAndSettle();
  });

  testWidgets('another tab brings the bars back', (tester) async {
    await openReader(tester);
    await scroll(tester, 400);
    bars(tester).show();
    await tester.pumpAndSettle();
    await tester.tap(tab('Mine'));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    expect(bars(tester).shown.value, 1);
  });

  testWidgets('bringing a verse above its buttons leaves the bars alone', (
    tester,
  ) async {
    await openReader(tester);
    await tester.tapAt(Offset(120, tester.getTopLeft(tab('Read')).dy - 40));
    await tester.pumpAndSettle();
    expect(bars(tester).shown.value, 1);
    expect(
      tester.getSize(find.byType(VerseActions)).height,
      VerseActions.heightOf(tester.element(find.byType(VerseActions))),
    );
  });

  testWidgets("the verse buttons stay above the system's own buttons", (
    tester,
  ) async {
    const systemButtons = 48.0;
    await openReader(tester);
    tester.view
      ..viewPadding = const FakeViewPadding(bottom: systemButtons)
      ..padding = const FakeViewPadding(bottom: systemButtons);
    await tester.pumpAndSettle();
    await tester.tap(verse(4).first);
    await tester.pumpAndSettle();
    double end() => tester.getRect(find.byType(VerseActions)).bottom;
    expect(end(), tester.getRect(tab('Read')).top - 7);
    await scroll(tester, 400);
    expect(bars(tester).shown.value, 0);
    expect(end(), phone.height - systemButtons);
  });

  testWidgets('a wide screen keeps its bars', (tester) async {
    await openReader(tester, size: const Size(1100, 800));
    await scroll(tester, 400);
    expect(bars(tester).shown.value, 1);
  });

  testWidgets('nothing moves for people who asked for less motion', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await openReader(tester);
    await scroll(tester, 400);
    expect(bars(tester).shown.value, 1);
    await tester.tap(tab('Mine'));
    await tester.pump();
    await tester.pump();
    for (final fade in tester.widgetList<FadeTransition>(
      find.descendant(
        of: find.byType(BarsScope),
        matching: find.byType(FadeTransition),
      ),
    )) {
      expect(fade.opacity.value, 1);
    }
  });
}
