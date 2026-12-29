import 'dart:convert';

import 'package:bible_app/bible/book.dart';
import 'package:bible_app/bible/reference.dart';
import 'package:bible_app/home/shelf.dart';
import 'package:bible_app/progress/chapter_read.dart';
import 'package:bible_app/progress/home_progress.dart';
import 'package:bible_app/progress/progress.dart';
import 'package:bible_app/reader/reader_controller.dart';
import 'package:bible_app/shell/navigation_item.dart';
import 'package:bible_app/theme/section_colors.dart';
import 'package:bible_app/user/backup.dart';
import 'package:bible_app/user/user_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump_app.dart';

const psalm23 = Reference(Book.psalms, 23);
const genesis1 = Reference(Book.genesis, 1);

UserDatabase database() {
  final user = UserDatabase.memory();
  addTearDown(user.close);
  return user;
}

Finder tab(String name) => find.widgetWithText(NavigationItem, name);

void main() {
  group('a chapter', () {
    test('is written as ranges and read back', () {
      const read = ChapterRead({1, 2, 3, 5, 9, 8}, 31);
      expect('$read', '1-3,5,8-9/31');
      expect(ChapterRead.parse('$read'), read);
      for (final wrong in [
        '',
        '1',
        '0-3/9',
        '5-2/9',
        '1-9999/9',
        'a/9',
        '1/0',
      ]) {
        expect(ChapterRead.parse(wrong), isNull, reason: wrong);
      }
    });

    test('adds up, and never passes the whole', () {
      const first = ChapterRead({1, 2}, 4);
      expect(first.part, 0.5);
      final both = first.joinedWith(const ChapterRead({3, 4, 5}, 4));
      expect(both.isWhole, isTrue);
      expect(both.part, 1);
    });
  });

  test('every chapter counts, and every section has its own colour', () {
    expect(Progress.of(Book.values, {}).chapters, 1189);
    expect(Section.values.map(sectionColor).toSet().length, 8);
  });

  test('a start shows, and only the end is 100%', () {
    Progress of(Map<Reference, ChapterRead> read) =>
        Progress.of([Book.ruth], read);
    expect(of({}).percent, '0%');
    expect(
      Progress.of(Book.values, {
        genesis1: const ChapterRead({1}, 31),
      }).percent,
      '<1%',
    );
    final read = {
      for (var i = 1; i <= 4; i++)
        Reference(Book.ruth, i): const ChapterRead({1, 2}, 2),
    };
    expect(of(read).percent, '100%');
    read[const Reference(Book.ruth, 4)] = const ChapterRead({1}, 2);
    expect(of(read).inChapters, '3 of 4');
    expect(of(read).percent, '87%');
  });

  test('progress is in the backup and joins what is there', () {
    final old = database()
      ..setChapterRead(genesis1, const ChapterRead({1, 2}, 31));
    final file = Backup.decode(old.backup().encode(DateTime(2027)));
    final here = database()
      ..setChapterRead(genesis1, const ChapterRead({3}, 31))
      ..restore(file);
    expect(here.chaptersRead(), {
      genesis1: const ChapterRead({1, 2, 3}, 31),
    });
    final before = utf8.encode(
      '{"format": "bible_app backup", "version": 1, '
      '"chapters_read": [{"place": "nowhere"}, 7]}',
    );
    expect(Backup.decode(before).chaptersRead, isEmpty);
  });

  group('reading', () {
    testWidgets('verses count once they stayed on the screen', (tester) async {
      final app = await pumpApp(tester, user: database());
      app.read(readerProvider.notifier).goTo(psalm23);
      await tester.tap(tab('Read'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(app.read(chaptersReadProvider), isEmpty);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(app.read(chaptersReadProvider)[psalm23]!.isWhole, isTrue);
    });

    testWidgets('text that flies past does not', (tester) async {
      final app = await pumpApp(tester, user: database());
      app.read(readerProvider.notifier).goTo(genesis1);
      await tester.tap(tab('Read'));
      await tester.pumpAndSettle();
      for (var i = 0; i < 12; i++) {
        await tester.dragFrom(const Offset(195, 700), const Offset(0, -600));
        await tester.pump(const Duration(milliseconds: 500));
      }
      expect(app.read(readerProvider).place, isNot(genesis1));
      expect(app.read(chaptersReadProvider), isEmpty);
    });

    testWidgets('nothing counts while another tab is in front', (tester) async {
      final app = await pumpApp(tester, user: database());
      await tester.tap(tab('Read'));
      await tester.pump();
      await tester.tap(tab('Mine'));
      await tester.pump();
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(app.read(chaptersReadProvider), isEmpty);
    });
  });

  group('Home', () {
    final shelves = find.descendant(
      of: find.byType(HomeProgress),
      matching: find.byType(SidewaysRow),
    );
    final oldBooks = shelves.first;
    final newBooks = shelves.last;
    Finder inside(Finder list) =>
        find.descendant(of: list, matching: find.byType(Scrollable));
    double place(WidgetTester tester, Finder within) =>
        tester.state<ScrollableState>(inside(within).first).position.pixels;

    testWidgets('lists every book of both testaments and opens one', (
      tester,
    ) async {
      final user = database()
        ..setChapterRead(psalm23, const ChapterRead({1, 2, 3, 4, 5, 6}, 6))
        ..setChapterRead(
          const Reference(Book.psalms, 24),
          const ChapterRead({1, 2}, 10),
        );
      final app = await pumpApp(
        tester,
        user: user,
        size: const Size(390, 2400),
      );
      expect(find.text('1 of 1189 chapters read'), findsOneWidget);
      for (final group in ['LAW', 'POETRY', 'PROPHET', 'GOSPEL']) {
        final inBooks = find.descendant(
          of: find.byType(HomeProgress),
          matching: find.text(group),
        );
        expect(inBooks, findsNothing);
      }
      for (final old in [true, false]) {
        final books = Book.values.where((b) => b.isOldTestament == old);
        final scrollable = inside(old ? oldBooks : newBooks);
        for (final book in books) {
          await tester.scrollUntilVisible(
            find.bySemanticsLabel(RegExp('^${book.title}, ')),
            100,
            scrollable: scrollable,
          );
        }
      }
      final psalms = find.bySemanticsLabel(RegExp('^Psalms, '));
      await tester.scrollUntilVisible(
        psalms,
        -100,
        scrollable: inside(oldBooks),
      );
      await tester.ensureVisible(psalms);
      await tester.pumpAndSettle();
      await tester.tap(psalms);
      await tester.pumpAndSettle();
      expect(find.text('1 of 150 chapters read'), findsOneWidget);
      expect(find.bySemanticsLabel('Chapter 23, read'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Chapter 24, 20% read'));
      await tester.pumpAndSettle();
      expect(app.read(readerProvider).place, const Reference(Book.psalms, 24));
    });

    testWidgets('the books run sideways, and a finger over them still moves '
        'Home', (tester) async {
      await pumpApp(tester);
      final home = find.byType(SingleChildScrollView).first;
      await tester.ensureVisible(oldBooks);
      await tester.pumpAndSettle();

      final start = place(tester, home);
      await tester.drag(oldBooks, const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(place(tester, oldBooks), greaterThan(200));
      expect(place(tester, newBooks), 0);
      expect(place(tester, home), start);

      await tester.drag(oldBooks, const Offset(0, 120));
      await tester.pumpAndSettle();
      expect(place(tester, home), lessThan(start));
    });

    testWidgets('fits large text on a small phone, and a desktop', (
      tester,
    ) async {
      await pumpApp(tester, size: const Size(320, 640), textScale: 2);
      expect(tester.takeException(), isNull);
      final matthew = find.text('Matthew');
      await tester.ensureVisible(matthew);
      await tester.pumpAndSettle();
      await tester.tap(matthew);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await pumpApp(tester, size: desktop);
      expect(tester.takeException(), isNull);
    });
  });
}
