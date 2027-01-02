import 'dart:ui' as ui;

import 'package:bible_app/app/app.dart';
import 'package:bible_app/bible/book.dart';
import 'package:bible_app/bible/reference.dart';
import 'package:bible_app/home/home_screen.dart';
import 'package:bible_app/main.dart' as app;
import 'package:bible_app/reader/reader_controller.dart';
import 'package:bible_app/reader/scrolling_text.dart';
import 'package:bible_app/shell/navigation_item.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// Times the frames of the real app while it scrolls. Run it in profile mode:
///
///     flutter drive --profile --no-dds \
///       --driver=test_driver/performance_driver.dart \
///       --target=integration_test/performance_test.dart
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized()
    // Draw every frame the app asks for, as it would without a test.
    ..framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 300 && finder.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(finder, findsAtLeast(1));
  }

  Future<void> flingThrough(
    WidgetTester tester,
    Finder list, {
    required int times,
  }) async {
    for (var i = 0; i < times; i++) {
      await tester.fling(list, Offset(0, i.isEven ? -500 : 400), 4000);
      await tester.pumpAndSettle();
    }
  }

  /// How long this machine takes, in milliseconds, for a fixed piece of work
  /// that uses none of the app's code: laying out the same long text. The
  /// middle of many tries, so that one interruption does not count.
  double yardstick() {
    final text = 'In the beginning God created the heaven and the earth. ' * 40;
    final tries = <int>[];
    for (var i = 0; i < 41; i++) {
      final watch = Stopwatch()..start();
      final builder = ui.ParagraphBuilder(ui.ParagraphStyle(fontSize: 18))
        // A different start each time, or the engine reuses the last layout.
        ..addText('$i $text');
      builder.build()
        ..layout(const ui.ParagraphConstraints(width: 360))
        ..dispose();
      tries.add(watch.elapsedMicroseconds);
    }
    tries.sort();
    return tries[tries.length ~/ 2] / 1000;
  }

  /// Scrolls [list] three times. Whatever else the machine does only adds to
  /// the times, by up to four times as much on GitHub, so the calmest round
  /// says most about the app.
  Future<void> measure(
    WidgetTester tester,
    Finder list, {
    required String key,
    required int times,
  }) async {
    num late(Object? round) =>
        (round! as Map)['90th_percentile_frame_build_time_millis'] as num;
    Object? best;
    for (var round = 0; round < 3; round++) {
      final before = yardstick();
      await binding.watchPerformance(
        () => flingThrough(tester, list, times: times),
        reportKey: key,
      );
      final now = binding.reportData![key] as Map<String, dynamic>;
      now['yardstick_millis'] = (before + yardstick()) / 2;
      if (best == null || late(now) < late(best)) best = now;
    }
    binding.reportData![key] = best;
  }

  testWidgets('scrolling', (tester) async {
    await app.main();
    await waitFor(tester, find.text('Psalms for the night'));
    await tester.pumpAndSettle();
    await measure(tester, find.byType(HomeScreen), key: 'home', times: 6);

    ProviderScope.containerOf(tester.element(find.byType(BibleApp)))
        .read(readerProvider.notifier)
        .goTo(const Reference(Book.psalms, 119));
    await tester.tap(find.widgetWithText(NavigationItem, 'Read'));
    await waitFor(tester, find.byType(ScrollingText));
    await tester.pumpAndSettle();
    await measure(tester, find.byType(ScrollingText), key: 'reader', times: 12);
  });
}
