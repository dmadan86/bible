import 'package:bible_app/app/router.dart';
import 'package:bible_app/app/routes.dart';
import 'package:bible_app/bible/bible_database.dart';
import 'package:bible_app/bible/book.dart';
import 'package:bible_app/bible/canon.dart';
import 'package:bible_app/bible/reference.dart';
import 'package:bible_app/home/home_screen.dart';
import 'package:bible_app/links/link_database.dart';
import 'package:bible_app/moments/moment_actions.dart';
import 'package:bible_app/moments/moments.dart';
import 'package:bible_app/moments/topic_screen.dart';
import 'package:bible_app/reader/chapter_scrubber.dart';
import 'package:bible_app/reader/reader_controller.dart';
import 'package:bible_app/reader/scrolling_text.dart';
import 'package:bible_app/reader/verse_block.dart';
import 'package:bible_app/shell/navigation_item.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/pump_app.dart';

/// Guards against work that grows without anyone noticing. Counts are exact on
/// every machine. Times are limits far above what is normal, so that only a
/// change of kind, such as a lost index, goes past them. Real speed is measured
/// on a device, see `integration_test/performance_test.dart`.
void main() {
  const psalm119 = Reference(Book.psalms, 119);

  /// How often widgets of type [T] are built during [action].
  Future<int> buildsOf<T extends Widget>(Future<void> Function() action) async {
    var count = 0;
    debugOnRebuildDirtyWidget = (element, _) {
      if (element.widget is T) count++;
    };
    try {
      await action();
    } finally {
      debugOnRebuildDirtyWidget = null;
    }
    return count;
  }

  Future<void> openReader(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(NavigationItem, 'Read'));
    await tester.pumpAndSettle();
  }

  /// The time for one call of [action], as the middle of many.
  Duration typical(int runs, void Function(int run) action) {
    final times = <Duration>[];
    for (var run = 0; run < runs; run++) {
      final watch = Stopwatch()..start();
      action(run);
      times.add(watch.elapsed);
    }
    times.sort();
    return times[runs ~/ 2];
  }

  test('any chapter is read from the database within a frame', () {
    final bible = BibleDatabase.open('assets/bible/kjv.sqlite');
    addTearDown(bible.close);
    expect(
      typical(200, (run) {
        final place = Canon.chapterAt(run * 5);
        bible.chapter(place.book, place.chapter);
      }),
      lessThan(const Duration(milliseconds: 8)),
    );
    expect(
      typical(20, (_) => bible.chapter(psalm119.book, psalm119.chapter)),
      lessThan(const Duration(milliseconds: 16)),
    );
  });

  test('links of a chapter are found without reading the whole table', () {
    final links = LinkDatabase.open('assets/links/links.sqlite');
    addTearDown(links.close);
    expect(
      typical(50, (run) => links.chaptersFrom(Canon.chapterAt(run * 20))),
      lessThan(const Duration(milliseconds: 50)),
    );
  });

  testWidgets('the longest chapter builds only what is near the screen', (
    tester,
  ) async {
    final container = await pumpApp(tester);
    container.read(readerProvider.notifier).goTo(psalm119);
    await openReader(tester);
    final built = find.byType(VerseBlock, skipOffstage: false);
    expect(built, findsAtLeast(5));
    expect(built.evaluate().length, lessThan(60));

    for (var i = 0; i < 10; i++) {
      await tester.fling(
        find.byType(ScrollingText),
        const Offset(0, -600),
        3000,
      );
      await tester.pumpAndSettle();
    }
    // Verses left behind are let go again.
    expect(built.evaluate().length, lessThan(60));
  });

  testWidgets('selecting a verse does not rebuild the others', (tester) async {
    final container = await pumpApp(tester);
    await openReader(tester);
    final reader = container.read(readerProvider.notifier);
    reader.toggleVerse(const Reference(Book.psalms, 23, 2));
    await tester.pumpAndSettle();
    final builds = await buildsOf<VerseBlock>(() async {
      reader.toggleVerse(const Reference(Book.psalms, 23, 3));
      await tester.pumpAndSettle();
    });
    // The one that was selected and the one that is now.
    expect(builds, lessThanOrEqualTo(2));
  });

  testWidgets('scrolling Home builds nothing again', (tester) async {
    await pumpApp(tester);
    final builds = await buildsOf<HomeScreen>(() async {
      await tester.fling(find.byType(HomeScreen), const Offset(0, -400), 2000);
      await tester.pumpAndSettle();
    });
    expect(builds, 0);
  });

  testWidgets('the scrubber opens one chapter, not all on the way', (
    tester,
  ) async {
    final container = await pumpApp(tester);
    await openReader(tester);
    final opened = <Reference>[];
    final watching = container.listen(readerProvider, (before, now) {
      if (before?.place != now.place) opened.add(now.place);
    });
    addTearDown(watching.close);
    final track = tester.getRect(find.byType(ChapterScrubber));
    final finger = await tester.startGesture(track.center);
    for (var i = 0; i < 30; i++) {
      await finger.moveBy(Offset(0, track.height / 80));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(opened, isEmpty);
    await finger.up();
    await tester.pumpAndSettle();
    expect(opened, hasLength(1));
    expect(opened.single.chapter, greaterThan(100));
  });

  testWidgets('verses of a topic are built as they come into view', (
    tester,
  ) async {
    final container = await pumpApp(tester);
    await tester.runAsync(() => container.read(momentsProvider.future));
    final topic = container.read(momentsProvider).requireValue.topics.first;
    container.read(routerProvider).go(AppRoutes.topic(topic.id));
    await tester.pumpAndSettle();
    final built = find.byType(MomentActions, skipOffstage: false);
    final here = find.descendant(
      of: find.byType(TopicScreen, skipOffstage: false),
      matching: built,
    );
    expect(here, findsAtLeast(1));
    expect(here.evaluate().length, lessThan(topic.verses.length));
  });

  testWidgets('a screen at rest draws no frames', (tester) async {
    await pumpApp(tester);
    expect(tester.binding.hasScheduledFrame, isFalse);
    await openReader(tester);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
