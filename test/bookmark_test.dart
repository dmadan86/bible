import 'package:bible_app/bible/book.dart';
import 'package:bible_app/bible/reference.dart';
import 'package:bible_app/reader/reader_controller.dart';
import 'package:bible_app/shell/navigation_item.dart';
import 'package:bible_app/theme/app_colors.dart';
import 'package:bible_app/user/bookmark.dart';
import 'package:bible_app/user/user_database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump_app.dart';

const verse = Reference(Book.psalms, 23, 4);
const other = Reference(Book.psalms, 23, 1);

void main() {
  test('a look is stored and read back', () {
    for (final look in [
      for (final color in BookmarkColor.values) BookmarkLook.color(color),
      for (final text in ['🙏', '❤️', '👨‍👩‍👧‍👦', '✝️', 'M'])
        BookmarkLook.lastCharacterOf(text)!,
    ]) {
      expect(BookmarkLook.parse(look.stored), look, reason: look.label);
    }
    expect(BookmarkLook.lastCharacterOf('  '), isNull);
    expect(BookmarkLook.lastCharacterOf('⭐🔥')!.emoji, '🔥');
    expect(BookmarkLook.parse('a colour from later'), BookmarkLook.plain);
  });

  test('every colour stands out, and carries the dark icon', () {
    double contrast(Color a, Color b) {
      final light = [a.computeLuminance(), b.computeLuminance()]..sort();
      return (light[1] + 0.05) / (light[0] + 0.05);
    }

    for (final colors in [AppColors.amber, AppColors.green]) {
      for (final color in BookmarkColor.values) {
        for (final ground in [
          colors.background,
          colors.surface,
          colors.accentTint,
          colors.onAccent,
        ]) {
          expect(
            contrast(color.on(colors), ground),
            greaterThanOrEqualTo(4.5),
            reason: color.label,
          );
        }
      }
    }
  });

  Future<UserDatabase> openVerse(
    WidgetTester tester, {
    double textScale = 1,
    Size size = phone,
  }) async {
    final user = UserDatabase.memory();
    addTearDown(user.close);
    final container = await pumpApp(
      tester,
      user: user,
      textScale: textScale,
      size: size,
    );
    container.read(readerProvider.notifier).goTo(verse);
    await tester.tap(find.widgetWithText(NavigationItem, 'Read'));
    await tester.pumpAndSettle();
    return user;
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  final button = find.byWidgetPredicate(
    (widget) => widget is Tooltip && widget.message == 'Bookmark',
  );

  testWidgets('a bookmark gets a colour, an emoji, or anything typed', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final user = await openVerse(tester);
    BookmarkLook? look() => user.marks()[verse]?.bookmark;

    // One tap is enough for a bookmark.
    await tap(tester, button);
    expect(look(), BookmarkLook.plain);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await tap(tester, find.bySemanticsLabel('Blue'));
    expect(look(), const BookmarkLook.color(BookmarkColor.blue));
    await tap(tester, find.bySemanticsLabel('🔥'));
    expect(look()!.emoji, '🔥');
    await tester.enterText(find.byType(TextField), '🔥🌿');
    await tester.pumpAndSettle();
    expect(look()!.emoji, '🌿');
    await tap(tester, find.text('Done'));
    expect(
      find.bySemanticsLabel(RegExp(r'^Verse 4\. .* Bookmarked, 🌿\.$')),
      findsOneWidget,
    );

    // The next one starts out like the last, and offers what is in use.
    ProviderScope.containerOf(tester.element(button))
        .read(readerProvider.notifier)
        .goTo(other);
    await tester.pumpAndSettle();
    await tap(tester, button);
    expect(user.marks()[other]!.bookmark!.emoji, '🌿');
    expect(find.bySemanticsLabel('🌿'), findsOneWidget);
    await tap(tester, find.text('Remove bookmark'));
    expect(user.marks().keys, [verse]);
    semantics.dispose();
  });

  testWidgets('the sheet fits every size at double text size', (tester) async {
    for (final size in [phone, tablet, desktop]) {
      await openVerse(tester, size: size, textScale: 2);
      await tap(tester, button);
      expect(tester.takeException(), isNull);
      expect(find.text('Remove bookmark'), findsOneWidget);
    }
  });
}
