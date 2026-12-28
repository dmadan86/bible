import 'package:bible_app/bible/bible_database.dart';
import 'package:bible_app/bible/book.dart';
import 'package:bible_app/bible/reference.dart';
import 'package:bible_app/home/home_screen.dart';
import 'package:bible_app/reader/reader_controller.dart';
import 'package:bible_app/reader/reader_screen.dart';
import 'package:bible_app/reader/scripture_text.dart';
import 'package:bible_app/search/reference_query.dart';
import 'package:bible_app/search/search_screen.dart';
import 'package:bible_app/widgets/verse_row.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump_app.dart';

Future<ProviderContainer> openSearch(
  WidgetTester tester, {
  Size size = phone,
  double textScale = 1,
}) async {
  final container = await pumpApp(tester, size: size, textScale: textScale);
  await tester.tap(find.bySemanticsLabel('Search'));
  await tester.pumpAndSettle();
  return container;
}

Future<void> type(WidgetTester tester, String words) async {
  await tester.enterText(find.byType(TextField), words);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pumpAndSettle();
}

void main() {
  group('typed places', () {
    for (final (typed, place) in [
      ('john 3:16', 'JHN.3.16'),
      ('John 3.16', 'JHN.3.16'),
      ('jn 3', null),
      ('1 cor 13', '1CO.13'),
      ('1cor13:4', '1CO.13.4'),
      ('ps 23', 'PSA.23'),
      ('Psalm 23', 'PSA.23'),
      ('psalms 23 1', 'PSA.23.1'),
      ('song of solomon 2', 'SNG.2'),
      ('jude 5', 'JUD.1.5'),
      ('ruth', 'RUT.1'),
      ('gen', null),
      ('gen 51', null),
      ('gen 0', null),
      ('gen 1:0', null),
      ('green pastures', null),
      ('', null),
    ]) {
      test('"$typed"', () {
        expect(parseTypedReference(typed)?.toString(), place);
      });
    }
  });

  group('database search', () {
    late BibleDatabase kjv;
    setUpAll(() => kjv = BibleDatabase.open('assets/bible/kjv.sqlite'));
    tearDownAll(() => kjv.close());

    test('finds every word, and the last one unfinished', () {
      final results = kjv.search('green past');
      final hit = results.hits.singleWhere(
        (hit) => hit.place == const Reference(Book.psalms, 23, 2),
      );
      expect(
        [
          for (final (start, end) in hit.matches)
            hit.text.substring(start, end),
        ],
        ['green', 'pastures'],
      );
      expect(hit.text, kjv.verseText(hit.place));
    });

    test('counts more than it returns', () {
      final results = kjv.search('lord', limit: 20);
      expect(results.hits, hasLength(20));
      expect(results.total, greaterThan(5000));
    });

    // A limit far above what is normal, against a change of kind.
    test('even a word in most verses is found quickly', () {
      kjv.search('the');
      final watch = Stopwatch()..start();
      kjv.search('the');
      expect(watch.elapsed, lessThan(const Duration(milliseconds: 500)));
    });

    test('nothing typed can break the query', () {
      for (final odd in [
        '"',
        '*',
        'a" OR "b',
        'NEAR(',
        'text:god',
        '-',
        '^god',
        "god's",
        '(((',
        r'\',
        ' ',
        'AND',
        "';--",
      ]) {
        expect(() => kjv.search(odd), returnsNormally, reason: odd);
      }
      expect(kjv.search('"').total, 0);
    });
  });

  test('emphasis keeps the text and the small capitals', () {
    const text = 'The LORD is my shepherd';
    const style = TextStyle(fontSize: 10);
    const mark = TextStyle(color: Color(0xFFFFFFFF));
    final spans = emphasise(scriptureSpans(text, style), [(4, 8)], mark);
    expect(spans.map((s) => s.text).join(), text);
    final marked = spans.where((s) => s.style?.color == mark.color).toList();
    expect(marked.map((s) => s.text), ['L', 'ORD']);
    expect(marked.last.style!.fontSize, 8);
  });

  testWidgets('a verse found by its words opens in the reader', (tester) async {
    final container = await openSearch(tester);
    await type(tester, 'green pastures');
    expect(find.text('1 verse'), findsOneWidget);
    await tester.tap(find.byType(VerseRow));
    await tester.pumpAndSettle();
    expect(find.byType(ReaderScreen), findsOneWidget);
    expect(
      container.read(readerProvider).selected,
      const Reference(Book.psalms, 23, 2),
    );
  });

  testWidgets('a place is offered by name', (tester) async {
    final container = await openSearch(tester);
    await type(tester, 'john 3:99');
    // There is no such verse, so the chapter is the nearest true answer.
    await tester.tap(find.text('Go to John 3'));
    await tester.pumpAndSettle();
    expect(container.read(readerProvider).place, const Reference(Book.john, 3));
  });

  testWidgets('says how much was found', (tester) async {
    await openSearch(tester);
    await type(tester, 'lord');
    expect(find.textContaining('The best 100 of 6,'), findsOneWidget);
    await type(tester, 'xylophone');
    expect(find.text('No verse has these words.'), findsOneWidget);
    await type(tester, 'x');
    expect(find.text('No verse has these words.'), findsNothing);
  });

  testWidgets('back returns to Home', (tester) async {
    await openSearch(tester);
    expect(find.byType(HomeScreen), findsNothing);
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('fits every size at double text size', (tester) async {
    for (final size in [phone, tablet, desktop]) {
      await openSearch(tester, size: size, textScale: 2);
      await type(tester, 'john 3');
      expect(tester.takeException(), isNull);
      expect(find.byType(SearchScreen), findsOneWidget);
    }
  });

  testWidgets('tap targets are large enough', (tester) async {
    final semantics = tester.ensureSemantics();
    await openSearch(tester);
    await type(tester, 'shepherd');
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    semantics.dispose();
  });
}
