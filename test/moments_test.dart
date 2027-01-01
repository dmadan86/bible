import 'dart:convert';
import 'dart:io';

import 'package:bible_app/app/router.dart';
import 'package:bible_app/app/routes.dart';
import 'package:bible_app/bible/bible_database.dart';
import 'package:bible_app/bible/book.dart';
import 'package:bible_app/bible/reference.dart';
import 'package:bible_app/moments/calendar_days.dart';
import 'package:bible_app/moments/daily_card.dart';
import 'package:bible_app/moments/daily_notes.dart';
import 'package:bible_app/moments/moments.dart';
import 'package:bible_app/moments/quote.dart';
import 'package:bible_app/moments/topic_screen.dart';
import 'package:bible_app/reader/passage.dart';
import 'package:bible_app/reader/reader_controller.dart';
import 'package:bible_app/theme/app_colors.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_device.dart';
import 'support/pump_app.dart';

final _json = jsonDecode(
  File('assets/content/moments.json').readAsStringSync(),
) as Map<String, Object?>;
final _moments = Moments.fromJson(_json);

Iterable<DateTime> _daysOf(int year) sync* {
  for (var day = 1; ; day++) {
    final date = DateTime(year, 1, day);
    if (date.year > year) return;
    yield date;
  }
}

Future<void> _press(WidgetTester tester, Finder button) async {
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  test('Easter falls where the calendar has it', () {
    for (final (year, month, day) in [
      (2024, 3, 31),
      (2025, 4, 20),
      (2026, 4, 5),
      (2027, 3, 28),
      (2038, 4, 25),
    ]) {
      expect(easter(year), DateTime(year, month, day));
    }
    expect(movableDay(DateTime(2026, 4, 3)), 'good-friday');
    expect(movableDay(DateTime(2026, 5, 24)), 'pentecost');
    expect(movableDay(DateTime(2026, 5, 10)), 'mothers-day');
    expect(movableDay(DateTime(2026, 6, 21)), 'fathers-day');
    expect(movableDay(DateTime(2026, 5, 11)), isNull);
  });

  test('every day of the year has a verse of its own', () {
    final days = (_json['days']! as Map<String, Object?>)
        .cast<String, String>();
    expect(days, hasLength(366));
    expect({
      for (final pick in days.values) pick.split('-').first,
    }, hasLength(366));
    for (final year in [2026, 2027, 2028]) {
      for (final day in _daysOf(year)) {
        final morning = _moments.morning(day);
        expect(_moments.evening(day).pick.first, isNot(morning.pick.first));
      }
    }
    expect(_moments.morning(DateTime(2027, 12, 25)).occasion, 'Christmas Day');
    expect(_moments.morning(DateTime(2027, 3, 28)).occasion, 'Easter Sunday');
  });

  test('all verses are in all translations of the app', () {
    final picks = {
      ...(_json['days']! as Map<String, Object?>).values,
      ...(_json['evenings']! as List<Object?>),
      for (final day in (_json['movable']! as Map<String, Object?>).values)
        (day! as Map<String, Object?>)['verse'],
      for (final topic in _moments.topics)
        for (final pick in topic.verses) pick.id,
    }.cast<String>();
    for (final id in ['kjv', 'web', 'bsb']) {
      final bible = BibleDatabase.open('assets/bible/$id.sqlite');
      addTearDown(bible.close);
      for (final pick in picks) {
        final verses = VersePick.parse(pick).verses;
        expect(Passage.of(bible, verses).verses, isNotEmpty, reason: pick);
      }
    }
    // No words are kept for verses that are never shown.
    final words = _json['words']! as Map<String, Object?>;
    expect(words.keys.toSet().difference(picks), isEmpty);
  });

  test('topics are complete and differ', () {
    expect(_moments.topics, hasLength(24));
    expect({for (final topic in _moments.topics) topic.id}, hasLength(24));
    for (final topic in _moments.topics) {
      expect(topic.verses.length, greaterThanOrEqualTo(8), reason: topic.id);
      expect({
        for (final pick in topic.verses) pick.id,
      }, hasLength(topic.verses.length));
    }
    expect({
      for (final topic in _moments.topics) topic.id,
    }, containsAll(TopicScreen.heavy));
  });

  test('the night begins at six and lasts until four', () {
    final day = DateTime(2026, 12, 30);
    expect(_moments.at(DateTime(2026, 12, 30, 17, 59)).evening, isFalse);
    final tonight = _moments.evening(day).pick;
    expect(_moments.at(DateTime(2026, 12, 30, 18)).pick, same(tonight));
    expect(_moments.at(DateTime(2026, 12, 31, 3, 59)).pick, same(tonight));
    expect(_moments.at(DateTime(2026, 12, 31, 4)).evening, isFalse);
  });

  testWidgets('Home greets with the verse, and changes when returned to', (
    tester,
  ) async {
    final device = FakeDevice()..time = DateTime(2026, 12, 30, 9);
    final app = await pumpApp(tester, device: device);
    expect(find.text('Verse of the day'), findsOneWidget);
    expect(find.textContaining('Better is the end'), findsOneWidget);
    expect(find.byType(Quote), findsOneWidget);

    device.time = DateTime(2026, 12, 30, 20);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(find.text('Verse for tonight'), findsOneWidget);

    await _press(
      tester,
      find.bySemanticsLabel('Read Philippians 4:6–7 in its chapter'),
    );
    expect(
      app.read(readerProvider).selected,
      const Reference(Book.philippians, 4, 6),
    );
  });

  testWidgets('a topic shows its verses with the words of a pastor', (
    tester,
  ) async {
    await pumpApp(tester, size: const Size(390, 1600));
    await _press(tester, find.bySemanticsLabel(RegExp('^Working in tech')));
    expect(find.byType(TopicScreen), findsOneWidget);
    expect(find.textContaining('Exodus 31:3'), findsOneWidget);
    expect(find.textContaining('emergency number'), findsNothing);
    await _press(tester, find.bySemanticsLabel('Back'));
    await _press(tester, find.bySemanticsLabel(RegExp('^Depression')));
    expect(find.textContaining('emergency number'), findsOneWidget);
    expect(find.byType(Quote), findsWidgets);
  });

  for (final id in ['depression', 'peoples']) {
    testWidgets('the topic $id fits large text and is for everyone', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final app = await pumpApp(
        tester,
        size: const Size(320, 640),
        textScale: 2,
      );
      app.read(routerProvider).go(AppRoutes.topic(id));
      await tester.pumpAndSettle();
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      semantics.dispose();
    });
  }

  testWidgets('daily notifications are sent only when asked for', (
    tester,
  ) async {
    final device = FakeDevice()..time = DateTime(2026, 12, 30, 9);
    final app = await pumpApp(tester, device: device);
    expect(device.planned, isEmpty);
    await _press(tester, find.bySemanticsLabel('Get a verse every day'));
    await _press(tester, find.text('In the morning'));
    expect(device.planned, hasLength(DailyNotesController.most));
    final first = device.planned.first;
    // Seven o'clock has passed today.
    expect(first.at, DateTime(2026, 12, 31, 7));
    expect(first.title, 'New Year’s Eve · 1 Samuel 7:12');
    expect(first.text, isNot(contains('¶')));

    await _press(tester, find.text('In the evening'));
    expect(device.planned, hasLength(DailyNotesController.most));
    expect(device.planned.first.at, DateTime(2026, 12, 30, 20, 30));

    await _press(tester, find.text('In the morning'));
    await _press(tester, find.text('In the evening'));
    expect(device.planned, isEmpty);
    expect(app.read(dailyNotesProvider).any, isFalse);
  });

  testWidgets('a choice is kept, and planned again at every start', (
    tester,
  ) async {
    final device = FakeDevice();
    final app = await pumpApp(
      tester,
      device: device,
      preferences: {'daily_evening': '1200', 'daily_morning': 'x'},
    );
    // Not while the app is opening.
    expect(device.planned, isEmpty);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(device.planned.first.at, DateTime(2026, 12, 28, 20));

    // Once a day is enough.
    final notes = app.read(dailyNotesProvider.notifier);
    device.planned = [];
    await notes.refresh();
    expect(device.planned, isEmpty);
    device.time = device.time.add(const Duration(days: 1));
    await notes.refresh();
    expect(device.planned.first.at, DateTime(2026, 12, 29, 20));
    expect(find.bySemanticsLabel('Get a verse every day'), findsNothing);
  });

  testWidgets('without permission nothing is turned on', (tester) async {
    final app = await pumpApp(tester, device: FakeDevice(allow: false));
    await _press(tester, find.bySemanticsLabel('Get a verse every day'));
    await _press(tester, find.text('In the morning'));
    expect(app.read(dailyNotesProvider).any, isFalse);
    expect(find.textContaining('Notifications are off'), findsOneWidget);
  });

  testWidgets('the verse stays readable on its picture', (tester) async {
    for (final picture in [
      DailyCard.morningPicture,
      DailyCard.eveningPicture,
    ]) {
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(extensions: const [AppColors.amber]),
          home: Center(
            child: RepaintBoundary(
              key: key,
              child: SizedBox(
                width: 350,
                height: 350,
                child: DailyPicture(picture: picture),
              ),
            ),
          ),
        ),
      );
      await tester.runAsync(
        () => precacheImage(AssetImage(picture), key.currentContext!),
      );
      await tester.pumpAndSettle();
      final data = await tester.runAsync(() async {
        final box =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await box.toImage();
        return image.toByteData();
      });
      var brightest = 0.0;
      // From the first line of the verse down.
      for (var i = 130 * 350 * 4; i < data!.lengthInBytes; i += 4) {
        final light = Color.fromARGB(
          255,
          data.getUint8(i),
          data.getUint8(i + 1),
          data.getUint8(i + 2),
        ).computeLuminance();
        if (light > brightest) brightest = light;
      }
      final white = const Color(0xFFECEAE4).computeLuminance() + 0.05;
      expect(white / (brightest + 0.05), greaterThan(4.5), reason: picture);
    }
  });
}
