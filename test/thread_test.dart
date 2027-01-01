import 'dart:convert';
import 'dart:io';

import 'package:bible_app/bible/bible_database.dart';
import 'package:bible_app/bible/book.dart';
import 'package:bible_app/bible/reference.dart';
import 'package:bible_app/home/hero_banner.dart';
import 'package:bible_app/home/home_content.dart';
import 'package:bible_app/reader/reader_controller.dart';
import 'package:bible_app/shell/navigation_item.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump_app.dart';

Future<ProviderContainer> openThread(
  WidgetTester tester, {
  Size size = phone,
  double textScale = 1,
}) async {
  final container = await pumpApp(tester, size: size, textScale: textScale);
  await tester.ensureVisible(find.byType(HeroBanner));
  await tester.pumpAndSettle();
  await tester.tap(find.byType(HeroBanner));
  await tester.pumpAndSettle();
  return container;
}

void main() {
  test('every snippet is in its verse of the King James Version', () {
    final json = jsonDecode(
      File('assets/content/threads.json').readAsStringSync(),
    ) as Map<String, Object?>;
    final kjv = BibleDatabase.open('assets/bible/kjv.sqlite');
    addTearDown(kjv.close);
    for (final entry in json['threads']! as List<Object?>) {
      final thread = Thread.fromJson(entry! as Map<String, Object?>);
      for (final (:place, :snippet) in thread.places) {
        final verse = kjv.verseText(place)!;
        for (final part in snippet.split(' … ')) {
          expect(verse, contains(part), reason: place.title);
        }
      }
    }
  });

  testWidgets('shows all nine places from first to last', (tester) async {
    final semantics = tester.ensureSemantics();
    await openThread(tester);
    expect(find.text('The shepherd'), findsOneWidget);
    expect(find.text('Genesis to Revelation'), findsOneWidget);
    expect(find.text('Genesis 49:24'), findsOneWidget);
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await tester.scrollUntilVisible(find.text('Revelation 7:17'), 100);
    semantics.dispose();
  });

  testWidgets('a place opens in the reader and is then the current one', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final container = await openThread(tester);
    await tester.tap(find.text('Psalm 23:1'));
    await tester.pumpAndSettle();
    expect(
      container.read(readerProvider).selected,
      const Reference(Book.psalms, 23, 1),
    );
    await tester.tap(find.widgetWithText(NavigationItem, 'Home'));
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(
        find.bySemanticsLabel('Psalm 23:1. The LORD is my shepherd'),
      ),
      isSemantics(isSelected: true, isButton: true),
    );
    semantics.dispose();
  });

  testWidgets('fits every size at double text size', (tester) async {
    for (final size in [phone, tablet, desktop]) {
      await openThread(tester, size: size, textScale: 2);
      expect(tester.takeException(), isNull);
      expect(find.text('The shepherd'), findsOneWidget);
    }
  });
}
