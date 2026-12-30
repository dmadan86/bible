import 'dart:io';

import 'package:bible_app/bible/book.dart';
import 'package:bible_app/bible/reference.dart';
import 'package:bible_app/home/cover_card.dart';
import 'package:bible_app/home/hero_banner.dart';
import 'package:bible_app/home/home_shelves.dart';
import 'package:bible_app/home/shelf.dart';
import 'package:bible_app/moments/daily_card.dart';
import 'package:bible_app/reader/reader_controller.dart';
import 'package:bible_app/reader/reader_screen.dart';
import 'package:bible_app/reader/verse_block.dart';
import 'package:bible_app/shell/navigation_item.dart';
import 'package:bible_app/theme/app_colors.dart';
import 'package:bible_app/theme/cover_colors.dart';
import 'package:bible_app/threads/thread_screen.dart';
import 'package:bible_app/user/user_database.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump_app.dart';

const psalm23 = Reference(Book.psalms, 23);

/// Someone who has read these chapters, the last one most recently.
UserDatabase readerOf(List<Reference> places) {
  final user = UserDatabase.memory();
  places.forEach(user.recordProgress);
  addTearDown(user.close);
  return user;
}

Finder shelf(String title) => find.widgetWithText(Shelf, title);

List<Cover> coversOn(WidgetTester tester, String title) =>
    tester.widget<Shelf>(shelf(title)).covers;

Finder tab(String label) => find.widgetWithText(NavigationItem, label);

Future<void> showCover(WidgetTester tester, Finder cover) async {
  await tester.ensureVisible(cover);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a new reader sees only what is true of them', (tester) async {
    await pumpApp(tester);
    expect(find.byType(HeroBanner), findsOneWidget);
    expect(shelf('Psalms for the night'), findsOneWidget);
    expect(find.byType(Shelf), findsOneWidget);
    expect(find.text('Top 10 in India this week'), findsNothing);
  });

  testWidgets('shelves follow what was read', (tester) async {
    await pumpApp(
      tester,
      user: readerOf([
        const Reference(Book.romans, 8),
        const Reference(Book.john, 15),
        psalm23,
      ]),
    );
    final recent = coversOn(tester, 'Pick up where you left off');
    expect(
      recent.map((c) => (c.label, c.lettering, c.caption, c.tag, c.meta)),
      [
        ('POETRY', '23', 'Psalms', 'Psalm 23', '23 of 150'),
        ('GOSPEL', 'John', 'Chapter 15', 'John 15', '15 of 21'),
        ('LETTER', 'Romans', 'Chapter 8', 'Romans 8', '8 of 16'),
      ],
    );

    final related = coversOn(tester, 'Because you read Psalm 23');
    expect(related, hasLength(10));
    expect(related.first.place, const Reference(Book.john, 10));
    expect(related.first.tag, 'John 10:11');
    expect(related.first.meta, '42 verses');
  });

  testWidgets('sizes and places match B-Home', (tester) async {
    await pumpApp(tester, user: readerOf([psalm23]));
    // The verse of the day and the moments of life were added above it.
    final banner = tester.getRect(find.byType(HeroBanner));
    expect(banner.left, 20);
    expect(banner.size, const Size(330, 204));
    final cover = tester.getRect(find.byType(CoverCard).first);
    expect(cover.left, 20);
    expect(cover.width, 124);
    // 30 to the shelf, a 26 px title and 12 more.
    expect(
      cover.top,
      tester.getRect(find.byType(DailyCard)).bottom + 30 + 26 + 12,
    );
    final night = find.descendant(
      of: shelf('Psalms for the night'),
      matching: find.byType(CoverCard),
    );
    expect(tester.getTopLeft(night.at(1)).dx, 20 + 124 + 12);
  });

  testWidgets('a cover opens its chapter in the reader', (tester) async {
    final container = await pumpApp(tester);
    await showCover(tester, find.byType(CoverCard).first);
    await tester.tap(find.byType(CoverCard).first);
    await tester.pumpAndSettle();
    expect(find.byType(ReaderScreen), findsOneWidget);
    expect(
      container.read(readerProvider).place,
      const Reference(Book.psalms, 91),
    );
  });

  for (final mode in ['scroll', 'swipe']) {
    testWidgets('a related cover opens at the linked verse in $mode mode', (
      tester,
    ) async {
      final container = await pumpApp(
        tester,
        user: readerOf([psalm23]),
        preferences: {'reading_mode': mode},
      );
      final cover = find
          .descendant(
            of: shelf('Because you read Psalm 23'),
            matching: find.byType(CoverCard),
          )
          .first;
      await showCover(tester, cover);
      await tester.tap(cover);
      await tester.pumpAndSettle();
      const verse = Reference(Book.john, 10, 11);
      expect(container.read(readerProvider).selected, verse);
      final block = find.byWidgetPredicate(
        (w) => w is VerseBlock && w.selected,
      );
      expect(tester.getTopLeft(block).dy, inInclusiveRange(40, 120));
      // Earlier verses are still there, above.
      await tester.drag(find.byType(ReaderScreen), const Offset(0, 300));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(block).dy, greaterThan(300));
      expect(container.read(readerProvider).place, verse.wholeChapter);
    });
  }

  testWidgets('the banner opens its thread', (tester) async {
    await pumpApp(tester);
    await showCover(tester, find.byType(HeroBanner));
    await tester.tap(find.byType(HeroBanner));
    await tester.pumpAndSettle();
    expect(find.byType(ThreadScreen), findsOneWidget);
  });

  testWidgets('a chapter counts as read after two seconds', (tester) async {
    await pumpApp(tester);
    await tester.tap(tab('Read'));
    await tester.pumpAndSettle();
    await tester.tap(tab('Home'));
    await tester.pumpAndSettle();
    expect(shelf('Pick up where you left off'), findsNothing);

    await tester.pump(ReaderScreen.dwell);
    await tester.pumpAndSettle();
    expect(
      coversOn(tester, 'Pick up where you left off').single.place,
      psalm23,
    );
    expect(shelf('Because you read Psalm 23'), findsOneWidget);
  });

  testWidgets('chapters passed on the way are not recorded', (tester) async {
    final container = await pumpApp(tester);
    await tester.tap(tab('Read'));
    await tester.pumpAndSettle();
    final reader = container.read(readerProvider.notifier);
    for (final book in [Book.titus, Book.philemon, Book.hebrews]) {
      reader.goTo(Reference(book, 1));
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.pump(ReaderScreen.dwell);
    await tester.tap(tab('Home'));
    await tester.pumpAndSettle();
    expect(coversOn(tester, 'Pick up where you left off').map((c) => c.place), [
      const Reference(Book.hebrews, 1),
    ]);
  });

  testWidgets('shelves can be dragged with a mouse', (tester) async {
    await pumpApp(tester, size: phone);
    final card = find.byType(CoverCard).at(1);
    await showCover(tester, card);
    final before = tester.getTopLeft(card).dx;
    await tester.drag(
      card,
      const Offset(-80, 0),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(card).dx, lessThan(before));
  });

  test('covers keep their text readable', () {
    for (final colors in [AppColors.amber, AppColors.green]) {
      for (final section in Section.values) {
        final cloth = CoverColors.of(section, colors);
        final a = cloth.background.computeLuminance() + 0.05;
        final b = cloth.foreground.computeLuminance() + 0.05;
        expect(a > b ? a / b : b / a, greaterThanOrEqualTo(4.5));
      }
    }
  });

  test('every book has a cover, and its source is written down', () {
    final sources = File('assets/covers/SOURCES.md').readAsStringSync();
    for (final book in Book.values) {
      expect(File('assets/${Cover.photoOf(book)}.jpg').existsSync(), isTrue);
      expect(sources, contains('`${book.name}.jpg`'));
    }
  });

  testWidgets('only covers near the screen load their picture', (tester) async {
    await pumpApp(tester, size: const Size(390, 2400));
    final loaded = tester
        .widgetList<CoverFace>(find.byType(CoverFace))
        .where((face) => face.photo?.startsWith('covers/') ?? false);
    expect(loaded, isNotEmpty);
    expect(loaded.length, lessThan(16));
  });

  testWidgets('pictures leave the lettering on covers readable', (
    tester,
  ) async {
    await pumpApp(tester);
    final covers = coversOn(tester, 'Psalms for the night');
    final photos = {for (final cover in covers) cover.photo!};
    expect(photos.length, 4);
    for (final book in Book.values) {
      photos.add(Cover.photoOf(book));
    }
    final key = GlobalKey();
    for (final (photo, label) in [
      for (final photo in photos) ...[(photo, ' '), (photo, '')],
    ]) {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData(extensions: const [AppColors.amber]),
            home: Center(
              child: RepaintBoundary(
                key: key,
                // The lettering is left out, to measure what is behind it.
                child: CoverFace(
                  section: Section.poetry,
                  label: label,
                  lettering: '',
                  caption: '',
                  photo: photo,
                ),
              ),
            ),
          ),
        ),
      );
      final face = tester.element(find.byType(CoverFace));
      final pixels = await tester.runAsync(() async {
        await precacheImage(AssetImage('assets/$photo.jpg'), face);
        await tester.pump();
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage();
        return image.toByteData();
      });
      double contrast(int left, int top, int right, int bottom) {
        var light = 0.0;
        for (var y = top; y < bottom; y++) {
          for (var x = left; x < right; x++) {
            final at = (y * 124 + x) * 4;
            light += Color.fromARGB(
              255,
              pixels!.getUint8(at),
              pixels.getUint8(at + 1),
              pixels.getUint8(at + 2),
            ).computeLuminance();
          }
        }
        light /= (right - left) * (bottom - top);
        final text = CoverColors.onPhoto.foreground.computeLuminance();
        return (text + 0.05) / (light + 0.05);
      }

      // The label, the big number and the caption.
      if (label.isNotEmpty) {
        expect(contrast(12, 12, 60, 24), greaterThan(4.5), reason: photo);
      }
      expect(contrast(12, 75, 112, 120), greaterThan(3), reason: photo);
      expect(contrast(12, 142, 112, 166), greaterThan(4.5), reason: photo);
    }
  });

  testWidgets('every book name fits its cover', (tester) async {
    for (final book in Book.values) {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ThemeData(extensions: const [AppColors.amber]),
            home: Material(
              child: CoverCard(
                cover: Cover.chapter(
                  Reference(book, 1),
                  tag: Reference(book, 1).title,
                  meta: '1 of ${book.chapterCount}',
                ),
                onTap: () {},
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull, reason: book.title);
    }
  });

  testWidgets('the ranked cover shows and speaks its number', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: ThemeData(extensions: const [AppColors.amber]),
          home: Material(
            child: CoverCard(
              cover: const Cover(
                place: psalm23,
                label: 'PSALM',
                lettering: '23',
                caption: 'My shepherd',
                tag: 'trust',
                meta: '6 verses',
                rank: 2,
              ),
              onTap: () {},
            ),
          ),
        ),
      ),
    );
    expect(find.text('NO. 2'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Number 2, Psalm 23, My shepherd, trust, 6 verses'),
      findsOneWidget,
    );
    expect(topTenEnabled, isFalse);
  });

  for (final (name, size) in [
    ('phone', phone),
    ('small phone', const Size(320, 568)),
    ('tablet', tablet),
  ]) {
    testWidgets('$name copes with triple text size and full shelves', (
      tester,
    ) async {
      final user = readerOf([
        const Reference(Book.firstThessalonians, 2),
        const Reference(Book.songOfSolomon, 2),
        psalm23,
      ]);
      await pumpApp(tester, size: size, textScale: 3, user: user);
      expect(tester.takeException(), isNull);
      expect(shelf('Because you read Psalm 23'), findsOneWidget);
    });
  }

  testWidgets('Home meets tap target and label guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    for (final size in [phone, desktop]) {
      await pumpApp(tester, size: size, user: readerOf([psalm23]));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    }
    expect(find.bySemanticsLabel('Psalm 23, 23 of 150'), findsOneWidget);
    handle.dispose();
  });
}
