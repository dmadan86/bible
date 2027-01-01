import 'package:bible_app/bible/book.dart';
import 'package:bible_app/bible/reference.dart';
import 'package:bible_app/mine/marked_screen.dart';
import 'package:bible_app/mine/mine_screen.dart';
import 'package:bible_app/reader/reader_controller.dart';
import 'package:bible_app/reader/reader_screen.dart';
import 'package:bible_app/settings/settings.dart';
import 'package:bible_app/shell/navigation_item.dart';
import 'package:bible_app/user/bookmark.dart';
import 'package:bible_app/user/user_database.dart';
import 'package:bible_app/user/verse_marks.dart';
import 'package:bible_app/widgets/bookmark_sign.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump_app.dart';

const john = Reference(Book.john, 3, 16);
const psalm = Reference(Book.psalms, 23, 4);
const genesis = Reference(Book.genesis, 1, 1);

/// Opens the marked verses in Mine, with a bookmark in John, a note in Psalms and a highlight in
/// Genesis, made in that order.
Future<ProviderContainer> openMarked(
  WidgetTester tester, {
  bool marked = true,
  double textScale = 1,
  Size size = phone,
}) async {
  final user = UserDatabase.memory();
  addTearDown(user.close);
  if (marked) {
    user
      ..setBookmark(john, BookmarkLook.plain)
      ..setNote(psalm, 'He becomes thou')
      ..setHighlight(genesis, MarkColor.accent);
  }
  final container = await pumpApp(
    tester,
    user: user,
    textScale: textScale,
    size: size,
  );
  await tester.tap(find.widgetWithText(NavigationItem, 'Mine'));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Highlights'));
  await tester.tap(find.text('Highlights'));
  await tester.pumpAndSettle();
  await choose(tester, 'All');
  return container;
}

Finder row(String start) => find.bySemanticsLabel(RegExp('^$start'));

Future<void> choose(WidgetTester tester, String kind) async {
  await tester.tap(find.text(kind));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('says what will show up while nothing is marked', (tester) async {
    await openMarked(tester, marked: false);
    expect(find.textContaining('show up here'), findsOneWidget);
    await choose(tester, 'Notes');
    expect(find.text('No notes yet.'), findsOneWidget);
  });

  testWidgets('sorts by date, or in the order of the Bible', (tester) async {
    final semantics = tester.ensureSemantics();
    await openMarked(tester);
    final places = {
      'Genesis': row(r'Genesis 1:1\. In the beginning.* Highlighted\.$'),
      'Psalm': row(r'Psalm 23:4\. Yea.* Note: He becomes thou$'),
      'John': row(r'John 3:16\. .*For God so loved.* Bookmarked\.$'),
    };
    List<String> shown() => places.keys.toList()
      ..sort(
        (a, b) => tester
            .getTopLeft(places[a]!)
            .dy
            .compareTo(tester.getTopLeft(places[b]!).dy),
      );
    expect(shown(), ['Genesis', 'Psalm', 'John']);
    final dates = find.textContaining(RegExp(r', 20\d\d$'));
    expect(dates, findsNWidgets(3));
    for (var i = 0; i < 3; i++) {
      expect(tester.getTopRight(dates.at(i)).dx, phone.width - 20);
    }
    for (final (order, expected) in [
      ('Oldest first', ['John', 'Psalm', 'Genesis']),
      ('Order of the Bible', ['Genesis', 'Psalm', 'John']),
    ]) {
      await tester.tap(find.bySemanticsLabel(RegExp('^Sort')));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(BottomSheet)).width, phone.width);
      await choose(tester, order);
      expect(shown(), expected, reason: order);
    }
    expect(find.text('He becomes thou'), findsOneWidget);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    semantics.dispose();
  });

  testWidgets('shows one kind at a time', (tester) async {
    final semantics = tester.ensureSemantics();
    await openMarked(tester);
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

  testWidgets('bookmarks can be narrowed to one look', (tester) async {
    final semantics = tester.ensureSemantics();
    final container = await openMarked(tester);
    await choose(tester, 'Bookmarks');
    // Nothing to choose from while they all look the same.
    expect(find.byType(BookmarkLooks), findsNothing);
    final marks = container.read(marksProvider.notifier)
      ..setBookmark(psalm, const BookmarkLook.color(MarkColor.red))
      ..setBookmark(genesis, BookmarkLook.lastCharacterOf('🙏')!);
    await tester.pumpAndSettle();
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));

    Future<void> only(String look) async {
      await tester.tap(find.bySemanticsLabel('Only $look'));
      await tester.pumpAndSettle();
    }

    await only('Red');
    expect(row('Psalm 23:4'), findsOneWidget);
    expect(row('John 3:16'), findsNothing);
    await only('🙏');
    expect(row('Genesis 1:1'), findsOneWidget);
    expect(row('Psalm 23:4'), findsNothing);
    // Tapped again, it shows all of them. So does losing the last of its kind.
    await only('🙏');
    expect(row('Psalm 23:4'), findsOneWidget);
    await only('🙏');
    marks.removeBookmark(genesis);
    await tester.pumpAndSettle();
    expect(row('John 3:16'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a verse opens in the reader', (tester) async {
    final container = await openMarked(tester);
    await tester.tap(find.text('John 3:16'));
    await tester.pumpAndSettle();
    expect(find.byType(ReaderScreen), findsOneWidget);
    expect(container.read(readerProvider).selected, john);
  });

  testWidgets('follows marks as they change', (tester) async {
    final container = await openMarked(tester);
    container.read(marksProvider.notifier).removeBookmark(john);
    await tester.pumpAndSettle();
    expect(find.text('John 3:16'), findsNothing);
  });

  testWidgets('follows the translation', (tester) async {
    final container = await openMarked(tester);
    expect(find.textContaining('Yea, though I walk'), findsOneWidget);
    container.read(settingsProvider.notifier).setTranslation('web');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('Yea, though I walk'), findsNothing);
    expect(find.textContaining('Even though I walk'), findsOneWidget);
  });

  testWidgets('fits every size at double text size', (tester) async {
    for (final size in [phone, tablet, desktop]) {
      await openMarked(tester, size: size, textScale: 2);
      expect(tester.takeException(), isNull);
      expect(find.byType(MarkedScreen), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(MineScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('Mine counts the marks, and each count opens its list', (
    tester,
  ) async {
    final container = await openMarked(tester);
    container
        .read(marksProvider.notifier)
        .setBookmark(genesis, BookmarkLook.plain);
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Highlights, 1'), findsOneWidget);
    expect(find.bySemanticsLabel('Notes, 1'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Bookmarks, 2'));
    await tester.pumpAndSettle();
    expect(row('John 3:16'), findsOneWidget);
    expect(row('Genesis 1:1'), findsOneWidget);
    expect(row('Psalm 23:4'), findsNothing);
  });
}
