import 'dart:io';
import 'dart:math' as math;

import 'package:bible_app/app/router.dart';
import 'package:bible_app/app/routes.dart';
import 'package:bible_app/bible/book.dart';
import 'package:bible_app/bible/reference.dart';
import 'package:bible_app/listen/listen_controller.dart';
import 'package:bible_app/progress/book_scenes.dart';
import 'package:bible_app/progress/chapter_read.dart';
import 'package:bible_app/progress/engraving.dart';
import 'package:bible_app/progress/scenes_view.dart';
import 'package:bible_app/reader/reader_controller.dart';
import 'package:bible_app/theme/app_colors.dart';
import 'package:bible_app/user/user_database.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump_app.dart';

const whole = ChapterRead({1, 2}, 2);
const half = ChapterRead({1}, 2);

Map<Reference, ChapterRead> exodus(Map<int, ChapterRead> read) => {
  for (final MapEntry(:key, :value) in read.entries)
    Reference(Book.exodus, key): value,
};

Future<ProviderContainer> openExodus(
  WidgetTester tester, {
  Map<int, ChapterRead> read = const {},
  Size size = phone,
  double textScale = 1,
}) async {
  final user = UserDatabase.memory();
  addTearDown(user.close);
  exodus(read).forEach(user.setChapterRead);
  final app = await pumpApp(
    tester,
    user: user,
    size: size,
    textScale: textScale,
  );
  app.read(routerProvider).go(AppRoutes.progress(Book.exodus));
  await tester.pumpAndSettle();
  return app;
}

void main() {
  test('scenes hold every chapter once, and have their pictures', () {
    for (final book in Book.values) {
      final found = BookScenes.of(book);
      if (found == null) continue;
      expect(
        [
          for (final scene in found.scenes)
            for (var i = scene.first; i <= scene.last; i++) i,
        ],
        List.generate(book.chapterCount, (i) => i + 1),
        reason: book.title,
      );
      final sources = File('assets/engravings/SOURCES.md').readAsStringSync();
      for (final name in [
        found.picture,
        for (final scene in found.scenes) scene.picture,
      ]) {
        expect(File('assets/engravings/$name.jpg').existsSync(), isTrue);
        expect(sources, contains('`$name.jpg`'));
      }
    }
  });

  test('reading goes on after the last chapter that was begun', () {
    int next(Map<int, ChapterRead> read) =>
        nextChapter(Book.exodus, exodus(read));
    expect(next({}), 1);
    expect(next({1: whole, 2: whole}), 3);
    expect(next({1: whole, 20: half}), 20);
    expect(next({20: whole}), 21);
    // After the end comes what was skipped.
    expect(next({1: whole, 40: whole}), 2);
    expect(next({for (var i = 1; i <= 40; i++) i: whole}), 1);
  });

  testWidgets('opens at the scene of the next chapter, and reads it', (
    tester,
  ) async {
    final app = await openExodus(
      tester,
      read: {for (var i = 1; i <= 14; i++) i: whole},
      size: const Size(390, 2000),
    );
    expect(find.text('14 of 40 chapters read'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Out of the river, Chapters 1 to 4, Read'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Chapter 14, read'), findsOneWidget);
    expect(find.bySemanticsLabel('Chapter 15, not read'), findsOneWidget);
    expect(find.bySemanticsLabel('Chapter 1, read'), findsNothing);
    final lit = {
      for (final picture in tester.widgetList<Engraving>(
        find.byType(Engraving),
      ))
        picture.name: picture.lit,
    };
    expect(lit['exodus-pharaoh'], 1);
    expect(lit['exodus-sea'], closeTo(2 / 6, 0.001));
    expect(lit['exodus-sinai'], 0);

    await tester.tap(find.text('Continue chapter 15'));
    await tester.pumpAndSettle();
    expect(app.read(readerProvider).place, const Reference(Book.exodus, 15));
  });

  testWidgets('a tap opens another scene, and closes it', (tester) async {
    final app = await openExodus(tester, size: const Size(390, 2000));
    final sinai = find.text('The mountain on fire');
    await tester.tap(sinai);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Chapter 1, not read'), findsNothing);
    expect(find.bySemanticsLabel('Chapter 20, not read'), findsOneWidget);
    await tester.tap(sinai);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Chapter 20, not read'), findsNothing);
    await tester.tap(sinai);
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Chapter 20, not read'));
    await tester.pumpAndSettle();
    expect(app.read(readerProvider).place, const Reference(Book.exodus, 20));
  });

  testWidgets('reads the next chapter aloud', (tester) async {
    final app = await openExodus(tester, read: {1: whole});
    await tester.tap(find.bySemanticsLabel('Listen to Exodus 2'));
    await tester.pumpAndSettle();
    final ListenState(:place, :playing) = app.read(listenProvider);
    expect(place, const Reference(Book.exodus, 2));
    expect(playing, isTrue);
  });

  testWidgets('has names and sizes that everyone can use', (tester) async {
    final handle = tester.ensureSemantics();
    await openExodus(tester, read: {1: whole});
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    handle.dispose();
  });

  for (final (name, size) in [
    ('a small phone', const Size(320, 568)),
    ('a landscape phone', const Size(844, 390)),
    ('a desktop', desktop),
  ]) {
    testWidgets('fits $name at triple text size', (tester) async {
      await openExodus(tester, size: size, textScale: 3);
      expect(tester.takeException(), isNull);
      await tester.drag(find.byType(ScenesView), const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  for (final colors in [
    AppColors.amber,
    AppColors.green,
    AppColors.amberDay,
    AppColors.greenDay,
  ]) {
    testWidgets('lit pictures leave the titles readable, on '
        '${colors.background}', (tester) async {
      rootBundle.clear();
      // Titles sit in the lower part. Behind them, text needs a calm
      // ground: 4.5 to 1 for the fainter of its two colours.
      const width = 390;
      const height = 170;
      const lines = 66;
      for (final scene in BookScenes.of(Book.exodus)!.scenes) {
        final key = GlobalKey();
        await tester.pumpWidget(
          Center(
            child: RepaintBoundary(
              key: key,
              child: SizedBox(
                width: width.toDouble(),
                height: height.toDouble(),
                child: MediaQuery(
                  data: const MediaQueryData(),
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Theme(
                      data: ThemeData(extensions: [colors]),
                      child: Engraving(
                        scene.picture,
                        color: scene.color,
                        lit: 1,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        final pixels = await tester.runAsync(() async {
          await precacheImage(
            AssetImage('assets/engravings/${scene.picture}.jpg'),
            key.currentContext!,
          );
          await tester.pump();
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          return (await boundary.toImage()).toByteData();
        });
        var light = 0.0;
        for (var y = height - lines; y < height; y++) {
          for (var x = 20; x < 260; x++) {
            final at = (y * width + x) * 4;
            light += Color.fromARGB(
              255,
              pixels!.getUint8(at),
              pixels.getUint8(at + 1),
              pixels.getUint8(at + 2),
            ).computeLuminance();
          }
        }
        final behind = light / (lines * 240);
        final text = colors.textDim.computeLuminance();
        expect(
          (math.max(text, behind) + 0.05) / (math.min(text, behind) + 0.05),
          greaterThan(4.5),
          reason: scene.title,
        );
      }
    });
  }
}
