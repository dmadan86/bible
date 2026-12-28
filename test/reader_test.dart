import 'package:bible_app/bible/bible_database.dart';
import 'package:bible_app/bible/bible_store.dart';
import 'package:bible_app/bible/book.dart';
import 'package:bible_app/bible/reference.dart';
import 'package:bible_app/reader/chapter_scrubber.dart';
import 'package:bible_app/reader/paged_text.dart';
import 'package:bible_app/reader/reader_controller.dart';
import 'package:bible_app/reader/scripture_text.dart';
import 'package:bible_app/reader/scrolling_text.dart';
import 'package:bible_app/reader/verse_block.dart';
import 'package:bible_app/settings/settings.dart';
import 'package:bible_app/shell/navigation_item.dart';
import 'package:bible_app/theme/app_colors.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump_app.dart';

Future<ProviderContainer> openReader(
  WidgetTester tester, {
  Size size = phone,
  double textScale = 1,
  Map<String, String> preferences = const {},
  BibleStore store = const ProjectBibleStore(),
}) async {
  final container = await pumpApp(
    tester,
    size: size,
    textScale: textScale,
    preferences: preferences,
    store: store,
  );
  await tester.tap(find.widgetWithText(NavigationItem, 'Read'));
  await tester.pumpAndSettle();
  return container;
}

Finder verse(int number) => find.byWidgetPredicate(
  (widget) => widget is VerseBlock && widget.verse.number == number,
);

VerseBlock verseWidget(WidgetTester tester, int number) =>
    tester.widget(verse(number).first);

class _FailingStore extends ProjectBibleStore {
  const _FailingStore();

  @override
  Future<BibleDatabase> open(Translation translation) =>
      Future.error(StateError('disk full'));
}

void main() {
  testWidgets('opens at Psalm 23 in the King James Version', (tester) async {
    await openReader(tester);
    expect(find.text('Psalm 23').hitTestable(), findsOneWidget);
    expect(find.text('KJV'), findsOneWidget);
    // Psalm 24, further down the page, has the same title.
    expect(find.text('A PSALM OF DAVID').first, findsOneWidget);
    expect(
      verseWidget(tester, 1).verse.text,
      'The LORD is my shepherd; I shall not want.',
    );
  });

  testWidgets('text sits where the design puts it', (tester) async {
    await openReader(tester);
    final number = find.descendant(
      of: verse(1).first,
      matching: find.text('1'),
    );
    expect(tester.getTopLeft(number).dx, 14);
    final line = find.descendant(
      of: verse(1).first,
      matching: find.textContaining('The L', findRichText: true),
    );
    expect(tester.getTopLeft(line.first).dx, 14 + 18 + 6);
  });

  testWidgets('turnover lines of poetry are indented 20 px', (tester) async {
    await openReader(tester);
    final parts = find.descendant(
      of: verse(4).first,
      matching: find.byType(RichText),
    );
    final lefts = {
      for (final element in parts.evaluate())
        (element.renderObject! as RenderBox).localToGlobal(Offset.zero).dx,
    };
    expect(lefts, containsAll([38.0, 58.0]));
  });

  testWidgets('tapping a verse selects it, tapping again clears it', (
    tester,
  ) async {
    await openReader(tester);
    await tester.tap(verse(2).first);
    await tester.pumpAndSettle();
    expect(verseWidget(tester, 2).selected, isTrue);
    expect(verseWidget(tester, 1).selected, isFalse);
    final box = tester.widget<Container>(
      find.descendant(of: verse(2), matching: find.byType(Container)).first,
    );
    expect(
      (box.decoration! as BoxDecoration).color,
      AppColors.amber.accentTint,
    );
    await tester.tap(verse(2).first);
    await tester.pumpAndSettle();
    expect(verseWidget(tester, 2).selected, isFalse);
  });

  group('scroll mode', () {
    testWidgets('runs on into the next chapter and renames the header', (
      tester,
    ) async {
      final container = await openReader(tester);
      for (var i = 0; i < 5; i++) {
        await tester.drag(find.byType(ScrollingText), const Offset(0, -400));
        await tester.pumpAndSettle();
      }
      final place = container.read(readerProvider).place;
      expect(place.book, Book.psalms);
      expect(place.chapter, greaterThan(23));
      expect(find.text(place.title), findsWidgets);
    });

    testWidgets('scrolls back into the chapter before', (tester) async {
      final container = await openReader(tester);
      await tester.drag(find.byType(ScrollingText), const Offset(0, 500));
      await tester.pumpAndSettle();
      expect(
        container.read(readerProvider).place,
        const Reference(Book.psalms, 22),
      );
    });

    testWidgets('stops cleanly at both ends of the Bible', (tester) async {
      final container = await openReader(
        tester,
        preferences: {'last_place': 'GEN.1'},
      );
      await tester.drag(find.byType(ScrollingText), const Offset(0, 900));
      await tester.pumpAndSettle();
      expect(container.read(readerProvider).place.book, Book.genesis);

      container
          .read(readerProvider.notifier)
          .goTo(const Reference(Book.revelation, 22));
      await tester.pumpAndSettle();
      for (var i = 0; i < 4; i++) {
        await tester.drag(find.byType(ScrollingText), const Offset(0, -900));
        await tester.pumpAndSettle();
      }
      expect(verse(21), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('swipe mode', () {
    const swipe = {'reading_mode': 'swipe'};

    testWidgets('turns one chapter per swipe, both ways', (tester) async {
      final container = await openReader(tester, preferences: swipe);
      expect(find.byType(PagedText), findsOneWidget);
      await tester.fling(find.byType(PagedText), const Offset(-300, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.text('Psalm 24').hitTestable(), findsOneWidget);
      await tester.fling(find.byType(PagedText), const Offset(300, 0), 1000);
      await tester.pumpAndSettle();
      expect(container.read(readerProvider).place.chapter, 23);
    });

    testWidgets('a swipe from the edge of a wide screen turns the page', (
      tester,
    ) async {
      final container = await openReader(
        tester,
        size: desktop,
        preferences: swipe,
      );
      await tester.flingFrom(
        Offset(desktop.width - 40, 450),
        const Offset(-400, 0),
        1000,
      );
      await tester.pumpAndSettle();
      expect(container.read(readerProvider).place.chapter, 24);
    });

    testWidgets('crosses from one book to the next', (tester) async {
      await openReader(tester, preferences: {...swipe, 'last_place': 'MAL.4'});
      await tester.fling(find.byType(PagedText), const Offset(-300, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.text('Matthew 1'), findsOneWidget);
    });
  });

  testWidgets('settings sheet changes mode, size and accent and saves them', (
    tester,
  ) async {
    final container = await openReader(tester);
    await tester.tap(find.text('Aa'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Swipe'));
    await tester.tap(find.bySemanticsLabel('Larger text'));
    await tester.tap(find.text('Green'));
    await tester.pumpAndSettle();
    final store = container.read(preferenceStoreProvider);
    expect(store.read('reading_mode'), 'swipe');
    expect(store.read('text_size'), '17');
    expect(store.read('accent'), 'green');
    expect(find.byType(PagedText), findsOneWidget);
    expect(verseWidget(tester, 1).textSize, 17);
  });

  testWidgets('picker opens any chapter in any translation', (tester) async {
    final container = await openReader(tester);
    await tester.tap(find.text('Psalm 23').hitTestable());
    await tester.pumpAndSettle();
    await tester.tap(find.text('WEB'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('John'),
      300,
      scrollable: find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(find.text('John'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Chapter 15'));
    await tester.pumpAndSettle();
    expect(
      container.read(readerProvider).place,
      const Reference(Book.john, 15),
    );
    expect(find.text('John 15').hitTestable(), findsOneWidget);
    expect(find.text('WEB'), findsOneWidget);
    expect(verseWidget(tester, 1).verse.text, contains('true vine'));
  });

  testWidgets('scrubber moves through the book', (tester) async {
    final container = await openReader(tester);
    final track = tester.getRect(find.byType(ChapterScrubber));
    await tester.dragFrom(track.center, Offset(0, track.height));
    await tester.pumpAndSettle();
    expect(container.read(readerProvider).place.chapter, 150);
    expect(find.text('Psalm 150').hitTestable(), findsOneWidget);
  });

  testWidgets('scrubber works with a screen reader', (tester) async {
    final handle = tester.ensureSemantics();
    final container = await openReader(tester);
    final scrubber = find.semantics.byValue('23 of 150');
    expect(scrubber, findsOne);
    tester.semantics.increase(scrubber);
    await tester.pumpAndSettle();
    expect(container.read(readerProvider).place.chapter, 24);
    handle.dispose();
  });

  testWidgets('screen readers get the title and verse 1 separately', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await openReader(tester);
    expect(find.semantics.byLabel('A Psalm of David.'), findsWidgets);
    expect(
      find.semantics.byLabel(
        'Verse 1. The LORD is my shepherd; I shall not want.',
      ),
      findsOne,
    );
    handle.dispose();
  });

  testWidgets('system bars are dark', (tester) async {
    await openReader(tester);
    expect(
      SystemChrome.latestStyle?.systemNavigationBarColor,
      const Color(0xFF000000),
    );
    expect(SystemChrome.latestStyle?.statusBarIconBrightness, Brightness.light);
  });

  testWidgets('one-chapter books have no scrubber', (tester) async {
    await openReader(tester, preferences: {'last_place': 'JUD.1'});
    expect(find.byType(ChapterScrubber), findsNothing);
  });

  testWidgets('reopens where the reader left off', (tester) async {
    await openReader(tester, preferences: {'last_place': 'ROM.8'});
    expect(find.text('Romans 8').hitTestable(), findsOneWidget);
  });

  testWidgets('damaged settings fall back to the defaults', (tester) async {
    final container = await openReader(
      tester,
      preferences: {
        'last_place': 'nonsense',
        'reading_mode': 'fly',
        'text_size': '900',
        'translation': 'gone',
      },
    );
    expect(find.text('Psalm 23').hitTestable(), findsOneWidget);
    expect(find.text('KJV'), findsOneWidget);
    expect(container.read(settingsProvider).readingMode, ReadingMode.scroll);
    expect(container.read(settingsProvider).textSize, Settings.maxTextSize);
  });

  testWidgets('says so when a translation cannot be opened', (tester) async {
    await openReader(tester, store: const _FailingStore());
    expect(find.text("This translation couldn't be opened."), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('labels inside a verse stand between its lines', (tester) async {
    await openReader(
      tester,
      preferences: {'last_place': 'SNG.1', 'translation': 'web'},
    );
    expect(
      find.descendant(of: verse(4), matching: find.text('FRIENDS')),
      findsWidgets,
    );
  });

  for (final mode in ReadingMode.values) {
    testWidgets('${mode.name}: triple text size does not overflow', (
      tester,
    ) async {
      await openReader(
        tester,
        size: const Size(320, 568),
        textScale: 3,
        preferences: {'reading_mode': mode.name, 'last_place': 'PSA.119'},
      );
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Aa'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  group('divine name', () {
    const style = TextStyle(fontSize: 20);
    List<String> parts(String text) => [
      for (final span in scriptureSpans(text, style)) span.text!,
    ];

    test('is set in small capitals', () {
      expect(parts('The LORD is'), ['The L', 'ORD', ' is']);
      expect(parts('the Lord GOD’s'), ['the Lord G', 'OD', '’s']);
    });

    test('is left alone inside an inscription', () {
      const text = 'KING OF KINGS, AND LORD OF LORDS.';
      expect(parts(text), [text]);
    });

    test('never changes the words', () {
      const text = 'LORD, the LORD GOD of hosts, O LORD';
      expect(parts(text).join(), text);
    });
  });
}
