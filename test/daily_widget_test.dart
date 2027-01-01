import 'dart:convert';

import 'package:bible_app/bible/book.dart';
import 'package:bible_app/bible/reference.dart';
import 'package:bible_app/moments/moments.dart';
import 'package:bible_app/moments/widget_verses.dart';
import 'package:bible_app/reader/reader_controller.dart';
import 'package:bible_app/settings/settings.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_device.dart';
import 'support/pump_app.dart';

void main() {
  late FakeDevice device;

  setUp(() {
    device = FakeDevice()..time = DateTime(2026, 12, 24, 9);
    device.widget.works = true;
  });

  Future<void> wait(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  }

  testWidgets('the home screen gets the verses the app shows', (tester) async {
    final app = await pumpApp(tester, device: device);
    // Not while the app is opening.
    expect(device.widget.kept, isEmpty);
    await wait(tester);

    final kept = device.widget.kept;
    expect(kept, hasLength((WidgetVerses.days + 1) * 2));
    final moments = await app.read(momentsProvider.future);
    for (final (index, verse) in kept.indexed) {
      // One follows the other without a gap.
      if (index > 0) expect(verse.from, kept[index - 1].until);
      for (final time in [
        verse.from,
        verse.until.subtract(const Duration(minutes: 1)),
      ]) {
        final daily = moments.at(time);
        expect(verse.verse, daily.pick.first, reason: '$time');
        expect(verse.evening, daily.evening, reason: '$time');
      }
      expect(verse.text, isNotEmpty);
      expect(verse.text, isNot(contains('¶')));
    }
    // The night that began yesterday is still there.
    expect(kept.first.from.isBefore(DateTime(2026, 12, 24)), isTrue);

    final christmas = kept.singleWhere(
      (verse) => verse.from == DateTime(2026, 12, 25, 4),
    );
    expect(christmas.label, 'Christmas Day');
    expect(christmas.special, isTrue);
    expect(christmas.share, contains(christmas.verse.title.split(':').first));
    final json = jsonDecode(jsonEncode(christmas)) as Map<String, Object?>;
    expect(json['from'], '2026-12-25T04:00');
    expect(json['until'], '2026-12-25T18:00');
    expect(Reference.tryParse(json['verse']! as String), christmas.verse);
  });

  testWidgets('once a day is enough, unless the Bible is changed', (
    tester,
  ) async {
    final app = await pumpApp(tester, device: device);
    await wait(tester);
    device.widget.kept = [];
    await app.read(widgetVersesProvider).refresh();
    expect(device.widget.kept, isEmpty);

    final before = app.read(settingsProvider).translationId;
    final other = before == 'web' ? 'kjv' : 'web';
    app.read(settingsProvider.notifier).setTranslation(other);
    await wait(tester);
    expect(device.widget.kept.first.place, endsWith(other.toUpperCase()));
  });

  testWidgets('a tapped verse opens in its chapter', (tester) async {
    final app = await pumpApp(tester, device: device);
    device.widget.taps.add(const Reference(Book.isaiah, 43, 19));
    await tester.pumpAndSettle();
    final verse = app.read(readerProvider).selected;
    expect(verse, const Reference(Book.isaiah, 43, 19));
  });

  testWidgets('the app offers to put the verse on the home screen', (
    tester,
  ) async {
    await pumpApp(tester, device: device);
    final button = find.bySemanticsLabel('Get a verse every day');
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Put it on the home screen'));
    await tester.pumpAndSettle();
    expect(device.widget.added, 1);
    expect(find.text('Put it on the home screen'), findsNothing);
  });

  testWidgets('an iPhone is told how to put it on the home screen', (
    tester,
  ) async {
    device.widget.addable = false;
    await pumpApp(tester, device: device);
    final button = find.bySemanticsLabel('Get a verse every day');
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('Put it on the home screen'), findsNothing);
    expect(find.textContaining('among the widgets'), findsOneWidget);
  });

  testWidgets('without a widget nothing is offered or prepared', (
    tester,
  ) async {
    device.widget.works = false;
    await pumpApp(tester, device: device);
    await wait(tester);
    expect(device.widget.kept, isEmpty);
    final button = find.bySemanticsLabel('Get a verse every day');
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('Put it on the home screen'), findsNothing);
    expect(find.textContaining('among the widgets'), findsNothing);
  });
}
