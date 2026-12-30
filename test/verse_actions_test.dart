import 'dart:convert';
import 'dart:ui' as ui;

import 'package:bible_app/bible/bible_database.dart';
import 'package:bible_app/bible/book.dart';
import 'package:bible_app/bible/chapter.dart';
import 'package:bible_app/bible/reference.dart';
import 'package:bible_app/device/calendar.dart';
import 'package:bible_app/reader/passage.dart';
import 'package:bible_app/reader/reader_controller.dart';
import 'package:bible_app/reader/verse_actions.dart';
import 'package:bible_app/reader/verse_block.dart';
import 'package:bible_app/reader/verse_card.dart';
import 'package:bible_app/shell/navigation_item.dart';
import 'package:bible_app/theme/app_colors.dart';
import 'package:bible_app/theme/app_theme.dart';
import 'package:bible_app/user/bookmark.dart';
import 'package:bible_app/user/user_database.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_device.dart';
import 'support/pump_app.dart';

const verse4 = Reference(Book.psalms, 23, 4);

/// Opens Psalm 23 with verse 4 selected.
Future<ProviderContainer> selectVerse(
  WidgetTester tester, {
  FakeDevice? device,
  UserDatabase? user,
  Size size = phone,
  double textScale = 1,
}) async {
  final container = await pumpApp(
    tester,
    device: device,
    user: user,
    size: size,
    textScale: textScale,
  );
  container.read(readerProvider.notifier).goTo(verse4);
  await tester.tap(find.widgetWithText(NavigationItem, 'Read'));
  await tester.pumpAndSettle();
  return container;
}

Finder action(String label) => find.descendant(
  of: find.byType(VerseActions),
  matching: find.byWidgetPredicate(
    (widget) => widget is Semantics && widget.properties.label == label,
  ),
);

Future<void> tapAction(WidgetTester tester, String label) async {
  await tester.ensureVisible(action(label));
  await tester.pumpAndSettle();
  await tester.tap(action(label));
  await tester.pumpAndSettle();
}

VerseBlock block(WidgetTester tester, int number) => tester.widget(
  find
      .byWidgetPredicate((w) => w is VerseBlock && w.verse.number == number)
      .first,
);

void main() {
  testWidgets('the panel has every action of the design, and Copy', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final container = await selectVerse(tester);
    for (final label in [
      'Highlight, theme colour',
      'Highlight, red',
      'Copy',
      'Share',
      'Note',
      'Compare',
      'Bookmark',
      'Remind',
      'Add to calendar',
      'Study',
    ]) {
      expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
      final size = tester.getSize(action(label));
      expect(size.width, greaterThanOrEqualTo(44), reason: label);
      expect(size.height, greaterThanOrEqualTo(48), reason: label);
    }
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    container.read(readerProvider.notifier).toggleVerse(verse4);
    await tester.pumpAndSettle();
    expect(find.byType(VerseActions), findsNothing);
    semantics.dispose();
  });

  testWidgets('Compare shows the verse in every Bible, and steps on', (
    tester,
  ) async {
    await selectVerse(tester);
    await tapAction(tester, 'Compare');
    final sheet = find.byType(BottomSheet);
    for (final id in ['kjv', 'web', 'bsb']) {
      final bible = BibleDatabase.open('assets/bible/$id.sqlite');
      addTearDown(bible.close);
      final spoken = Verse.spoken(bible.verseText(verse4)!);
      final words = find.descendant(
        of: sheet,
        matching: find.byWidgetPredicate(
          (w) => w is Text && w.semanticsLabel == spoken,
        ),
      );
      expect(words, findsOneWidget, reason: id);
    }
    Finder title(String text) =>
        find.descendant(of: sheet, matching: find.text(text));
    Future<void> step(String label) async {
      await tester.tap(find.bySemanticsLabel(label));
      await tester.pumpAndSettle();
    }

    expect(title('Psalm 23:4'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await step('Next verse');
    }
    expect(title('Psalm 24:1'), findsOneWidget);
    await step('Previous verse');
    expect(title('Psalm 23:6'), findsOneWidget);
  });

  testWidgets('Compare says when a Bible leaves the verse out, and stops at '
      'the ends', (tester) async {
    final app = await selectVerse(tester);
    // Not in the oldest copies, so the newer translation has it in a note.
    app
        .read(readerProvider.notifier)
        .goTo(const Reference(Book.matthew, 17, 21));
    await tester.pumpAndSettle();
    await tapAction(tester, 'Compare');
    expect(find.text('This Bible leaves the verse out.'), findsOneWidget);
    await tester.tapAt(const Offset(195, 20));
    await tester.pumpAndSettle();

    app.read(readerProvider.notifier).goTo(const Reference(Book.genesis, 1, 1));
    await tester.pumpAndSettle();
    await tapAction(tester, 'Compare');
    expect(find.bySemanticsLabel('Previous verse'), findsNothing);
    expect(find.bySemanticsLabel('Next verse'), findsOneWidget);
  });

  testWidgets('a verse tapped at the bottom stays above the bar', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.widgetWithText(NavigationItem, 'Read'));
    await tester.pumpAndSettle();
    final tabs = tester.getRect(find.widgetWithText(NavigationItem, 'Read'));
    await tester.tapAt(Offset(120, tabs.top - 30));
    await tester.pumpAndSettle();
    final chosen = find.byWidgetPredicate((w) => w is VerseBlock && w.selected);
    expect(
      tester.getRect(chosen).bottom,
      lessThanOrEqualTo(tester.getRect(find.byType(VerseActions)).top),
    );
  });

  testWidgets('a highlight and a bookmark stay after the verse is left', (
    tester,
  ) async {
    final user = UserDatabase.memory();
    addTearDown(user.close);
    final container = await selectVerse(tester, user: user);
    await tapAction(tester, 'Highlight, theme colour');
    await tapAction(tester, 'Bookmark');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    container.read(readerProvider.notifier).toggleVerse(verse4);
    await tester.pumpAndSettle();
    expect(block(tester, 4).selected, isFalse);
    expect(block(tester, 4).marks.highlighted, isTrue);
    expect(block(tester, 4).marks.bookmark, BookmarkLook.plain);
    expect(user.marks().keys, [verse4]);

    container.read(readerProvider.notifier).toggleVerse(verse4);
    await tester.pumpAndSettle();
    await tapAction(tester, 'Highlight, theme colour');
    await tapAction(tester, 'Bookmark');
    await tester.tap(find.text('Remove bookmark'));
    await tester.pumpAndSettle();
    expect(user.marks(), isEmpty);
  });

  testWidgets('several verses are highlighted, bookmarked and copied at once', (
    tester,
  ) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    final user = UserDatabase.memory();
    addTearDown(user.close);
    final app = await selectVerse(tester, user: user);
    final reader = app.read(readerProvider.notifier);
    const verse2 = Reference(Book.psalms, 23, 2);
    const verse3 = Reference(Book.psalms, 23, 3);
    reader
      ..toggleVerse(verse2)
      ..toggleVerse(verse3);
    await tester.pumpAndSettle();
    expect(find.text('Psalm 23:2–4'), findsOneWidget);
    reader.toggleVerse(verse3);
    await tester.pumpAndSettle();
    expect(find.text('Psalm 23:2, 4'), findsOneWidget);

    await tapAction(tester, 'Highlight, teal');
    expect(user.marks().keys, {verse2, verse4});
    expect(block(tester, 4).marks.highlight, MarkColor.teal);
    await tapAction(tester, 'Highlight, blue');
    expect(user.marks()[verse2]!.highlight, MarkColor.blue);
    await tapAction(tester, 'Highlight, blue');
    expect(user.marks(), isEmpty);

    await tapAction(tester, 'Bookmark');
    expect(find.text('Bookmark on Psalm 23:2, 4'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(user.marks().keys, {verse2, verse4});

    await tapAction(tester, 'Copy');
    expect(copied, startsWith('He maketh me to lie down'));
    expect(copied, contains('still waters.\nYea, though I walk'));
    expect(copied, endsWith('they comfort me.\nPsalm 23:2, 4 (KJV)'));

    await tapAction(tester, 'Clear selection');
    expect(find.byType(VerseActions), findsNothing);
  });

  testWidgets('a verse tapped after an action leaves the others alone', (
    tester,
  ) async {
    final user = UserDatabase.memory();
    addTearDown(user.close);
    final app = await selectVerse(tester, user: user);
    final reader = app.read(readerProvider.notifier);
    const verse5 = Reference(Book.psalms, 23, 5);
    await tapAction(tester, 'Bookmark');
    await tester.tap(find.bySemanticsLabel('Blue'));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    reader.toggleVerse(verse5);
    await tester.pumpAndSettle();
    expect(app.read(readerProvider).verses, [verse5]);
    await tapAction(tester, 'Highlight, teal');
    expect(
      user.marks()[verse4]!.bookmark,
      const BookmarkLook.color(MarkColor.blue),
    );
    expect(user.marks()[verse4]!.highlight, isNull);
    // One more tap still takes a verse out.
    reader.toggleVerse(verse5);
    expect(app.read(readerProvider).verses, isEmpty);
  });

  testWidgets('a verse in another chapter starts a new selection', (
    tester,
  ) async {
    final app = await selectVerse(tester);
    const other = Reference(Book.psalms, 24, 1);
    app.read(readerProvider.notifier).toggleVerse(other);
    expect(app.read(readerProvider).verses, [other]);
  });

  testWidgets('a passage too long to read as a picture is shared as text', (
    tester,
  ) async {
    final device = FakeDevice();
    final app = await selectVerse(tester, device: device);
    app
        .read(readerProvider.notifier)
        .goTo(const Reference(Book.psalms, 119, 1));
    for (var verse = 2; verse <= 20; verse++) {
      app
          .read(readerProvider.notifier)
          .toggleVerse(Reference(Book.psalms, 119, verse));
    }
    await tester.pumpAndSettle();
    await tapAction(tester, 'Share');
    expect(find.text('Share picture'), findsNothing);
    await tester.tap(find.text('Share text'));
    await tester.pumpAndSettle();
    expect(device.sharedTexts.single, endsWith('Psalm 119:1–20 (KJV)'));
  });

  testWidgets('the panel leaves room to read on a phone held sideways', (
    tester,
  ) async {
    await selectVerse(tester, size: const Size(844, 390));
    expect(tester.takeException(), isNull);
    expect(find.text('Psalm 23:4'), findsNothing);
    expect(action('Clear selection'), findsOneWidget);
    expect(
      tester.getSize(find.byType(VerseActions)).height,
      lessThan(390 * 0.4),
    );
  });

  testWidgets('a note is kept as it is typed, and can be deleted', (
    tester,
  ) async {
    final user = UserDatabase.memory();
    addTearDown(user.close);
    await selectVerse(tester, user: user);
    await tapAction(tester, 'Note');
    await tester.enterText(find.byType(TextField), 'He becomes thou');
    // Closed by the barrier, not by Done.
    await tester.tapAt(const Offset(200, 20));
    await tester.pumpAndSettle();
    expect(user.marks()[verse4]!.note, 'He becomes thou');

    await tapAction(tester, 'Note');
    expect(find.text('He becomes thou'), findsOneWidget);
    await tester.tap(find.text('Delete note'));
    await tester.pumpAndSettle();
    expect(user.marks(), isEmpty);
  });

  testWidgets('a reminder is scheduled, listed on Home and removed', (
    tester,
  ) async {
    final device = FakeDevice();
    await selectVerse(tester, device: device);
    await tapAction(tester, 'Remind');
    await tester.tap(find.textContaining('Tomorrow'));
    await tester.pumpAndSettle();
    final reminder = device.scheduled.keys.single;
    expect(reminder.verse, verse4);
    expect(reminder.at.isAfter(DateTime.now()), isTrue);
    expect(reminder.at.hour, 8);
    expect(device.scheduled.values.single, startsWith('Yea, though I walk'));
    expect(find.textContaining('Reminder set for'), findsOneWidget);

    await tester.tap(find.widgetWithText(NavigationItem, 'Home'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Reminders'));
    await tester.pumpAndSettle();
    expect(find.text('Psalm 23:4'), findsOneWidget);
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(device.scheduled, isEmpty);
    expect(find.textContaining('No reminders'), findsOneWidget);
  });

  for (final (device, message) in [
    (FakeDevice(allow: false), 'Notifications are off'),
    (FakeDevice(failing: true), "couldn't be set"),
  ]) {
    testWidgets('no reminder is kept when: $message', (tester) async {
      final user = UserDatabase.memory();
      addTearDown(user.close);
      await selectVerse(tester, device: device, user: user);
      await tapAction(tester, 'Remind');
      await tester.tap(find.textContaining('Tomorrow'));
      await tester.pumpAndSettle();
      expect(find.textContaining(message), findsOneWidget);
      expect(user.remindersAfter(DateTime.now()), isEmpty);
    });
  }

  testWidgets('tapping a reminder opens its verse, every time', (tester) async {
    final device = FakeDevice();
    final container = await pumpApp(tester, device: device);
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.widgetWithText(NavigationItem, 'Home'));
      await tester.pumpAndSettle();
      device.taps.add(verse4);
      await tester.pumpAndSettle();
      expect(container.read(readerProvider).selected, verse4);
      expect(find.byType(VerseActions), findsOneWidget);
    }
  });

  testWidgets('proposes a calendar event with the verse in it', (tester) async {
    final device = FakeDevice();
    await selectVerse(tester, device: device);
    await tapAction(tester, 'Add to calendar');
    final entry = device.entries.single;
    expect(entry.title, 'Psalm 23:4');
    expect(entry.notes, endsWith('they comfort me.\nPsalm 23:4 (KJV)'));
    expect(entry.start.isAfter(DateTime.now()), isTrue);
    expect(entry.start.minute, 0);
  });

  testWidgets('shares the verse as text and as a picture', (tester) async {
    final device = FakeDevice();
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    await selectVerse(tester, device: device);
    await tapAction(tester, 'Share');
    await tester.tap(find.text('Share text'));
    await tester.pumpAndSettle();
    const text =
        'Yea, though I walk through the valley of the shadow of death, I will '
        'fear no evil: for thou art with me; thy rod and thy staff they '
        'comfort me.\nPsalm 23:4 (KJV)';
    expect(device.sharedTexts, [text]);

    await tester.runAsync(() async {
      await tester.tap(find.text('Share picture'));
      for (var i = 0; i < 100 && device.sharedImages.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      final MapEntry(key: name, value: png) =
          device.sharedImages.entries.single;
      expect(name, 'Psalm-23-4.png');
      final codec = await ui.instantiateImageCodec(png);
      final image = (await codec.getNextFrame()).image;
      expect((image.width, image.height), (1080, 1080));
      image.dispose();
      codec.dispose();
    });

    await tester.tap(find.text('Copy text'));
    await tester.pumpAndSettle();
    expect(copied, text);
  });

  testWidgets('the longest verse fits its picture', (tester) async {
    final bible = await const ProjectBibleStore().open(
      (await const ProjectBibleStore().translations()).first,
    );
    addTearDown(bible.close);
    Verse? longest;
    for (final book in Book.values) {
      for (var chapter = 1; chapter <= book.chapterCount; chapter++) {
        for (final verse in bible.chapter(book, chapter).verses) {
          if (verse.text.length > (longest?.text.length ?? 0)) longest = verse;
        }
      }
    }
    final passage = Passage.of(bible, const [Reference(Book.esther, 8, 9)]);
    expect(passage.verses.single.text, longest!.text);
    expect(VerseCard.holds(passage), isTrue);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(AppColors.amber),
        home: Center(
          child: VerseCard(passage: passage, translation: 'KJV'),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    final text = find.textContaining(
      longest.text.substring(0, 12),
      findRichText: true,
    );
    expect(tester.getSize(text.first).height, lessThanOrEqualTo(230));
  });

  for (final size in [phone, const Size(320, 568), tablet, desktop]) {
    testWidgets('sheets hold triple text at ${size.width}', (tester) async {
      await selectVerse(tester, size: size, textScale: 3);
      for (final label in ['Note', 'Remind', 'Share']) {
        await tapAction(tester, label);
        expect(tester.takeException(), isNull, reason: label);
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
      }
    });
  }

  test('writes a calendar file that follows the format', () {
    final file = iCalendar((
      title: 'Psalm 23:4',
      notes: 'one, two; three\nनमस्ते ${'long ' * 30}',
      start: DateTime.utc(2027, 1, 2, 8),
      end: DateTime.utc(2027, 1, 2, 8, 30),
    ), now: DateTime.utc(2026, 12, 28));
    expect(file, contains('DTSTART:20270102T080000Z\r\n'));
    expect(file, contains(r'one\, two\; three\nनमस्ते'));
    for (final line in file.split('\r\n')) {
      expect(utf8.encode(line).length, lessThanOrEqualTo(75));
    }
    expect(file, endsWith('END:VCALENDAR\r\n'));
  });
}
