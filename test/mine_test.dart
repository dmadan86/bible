import 'package:bible_app/bible/book.dart';
import 'package:bible_app/bible/reference.dart';
import 'package:bible_app/mine/mine_screen.dart';
import 'package:bible_app/reader/reader_controller.dart';
import 'package:bible_app/reader/reader_screen.dart';
import 'package:bible_app/settings/settings.dart';
import 'package:bible_app/shell/navigation_item.dart';
import 'package:bible_app/user/user_database.dart';
import 'package:bible_app/user/verse_marks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump_app.dart';

const john = Reference(Book.john, 3, 16);
const psalm = Reference(Book.psalms, 23, 4);
const genesis = Reference(Book.genesis, 1, 1);

/// Opens Mine with a bookmark in John, a note in Psalms and a highlight in
/// Genesis, made in that order.
Future<ProviderContainer> openMine(
  WidgetTester tester, {
  bool marked = true,
  double textScale = 1,
  Size size = phone,
}) async {
  final user = UserDatabase.memory();
  addTearDown(user.close);
  if (marked) {
    user
      ..setBookmarked(john, true)
      ..setNote(psalm, 'He becomes thou')
      ..setHighlighted(genesis, true);
  }
  final container = await pumpApp(
    tester,
    user: user,
    textScale: textScale,
    size: size,
  );
  await tester.tap(find.widgetWithText(NavigationItem, 'Mine'));
  await tester.pumpAndSettle();
  return container;
}

Finder row(String start) => find.bySemanticsLabel(RegExp('^$start'));

Future<void> choose(WidgetTester tester, String kind) async {
  await tester.tap(find.text(kind));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('says what will show up while nothing is marked', (tester) async {
    await openMine(tester, marked: false);
    expect(find.textContaining('show up here'), findsOneWidget);
    await choose(tester, 'Notes');
    expect(find.text('No notes yet.'), findsOneWidget);
  });

  testWidgets('lists marked verses in the order of the Bible', (tester) async {
    final semantics = tester.ensureSemantics();
    await openMine(tester);
    final tops = [
      row(r'Genesis 1:1\. In the beginning.* Highlighted\.$'),
      row(r'Psalm 23:4\. Yea.* Note: He becomes thou$'),
      row(r'John 3:16\. .*For God so loved.* Bookmarked\.$'),
    ].map((finder) => tester.getTopLeft(finder).dy).toList();
    expect(tops, [...tops]..sort());
    expect(find.text('He becomes thou'), findsOneWidget);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    semantics.dispose();
  });

  testWidgets('shows one kind at a time', (tester) async {
    final semantics = tester.ensureSemantics();
    await openMine(tester);
    for (final (kind, place) in [
      ('Highlights', 'Genesis 1:1'),
      ('Bookmarks', 'John 3:16'),
      ('Notes', 'Psalm 23:4'),
    ]) {
      await choose(tester, kind);
      for (final other in ['Genesis 1:1', 'John 3:16', 'Psalm 23:4']) {
        expect(
          row(other),
          other == place ? findsOneWidget : findsNothing,
          reason: '$other under $kind',
        );
      }
    }
    semantics.dispose();
  });

  testWidgets('a verse opens in the reader', (tester) async {
    final container = await openMine(tester);
    await tester.tap(find.text('John 3:16'));
    await tester.pumpAndSettle();
    expect(find.byType(ReaderScreen), findsOneWidget);
    expect(container.read(readerProvider).selected, john);
  });

  testWidgets('follows marks as they change', (tester) async {
    final container = await openMine(tester);
    container.read(marksProvider.notifier).toggleBookmark(john);
    await tester.pumpAndSettle();
    expect(find.text('John 3:16'), findsNothing);
  });

  testWidgets('follows the translation', (tester) async {
    final container = await openMine(tester);
    expect(find.textContaining('Yea, though I walk'), findsOneWidget);
    container.read(settingsProvider.notifier).setTranslation('web');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('Yea, though I walk'), findsNothing);
    expect(find.textContaining('Even though I walk'), findsOneWidget);
  });

  testWidgets('fits every size at double text size', (tester) async {
    for (final size in [phone, tablet, desktop]) {
      await openMine(tester, size: size, textScale: 2);
      expect(tester.takeException(), isNull);
      expect(find.byType(MineScreen), findsOneWidget);
    }
  });
}
