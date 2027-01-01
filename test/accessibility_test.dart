import 'dart:math';

import 'package:bible_app/app/router.dart';
import 'package:bible_app/app/routes.dart';
import 'package:bible_app/bible/book.dart';
import 'package:bible_app/bible/reference.dart';
import 'package:bible_app/reader/reader_controller.dart';
import 'package:bible_app/reader/verse_block.dart';
import 'package:bible_app/shell/navigation_item.dart';
import 'package:bible_app/theme/app_colors.dart';
import 'package:bible_app/theme/section_colors.dart';
import 'package:bible_app/user/bookmark.dart';
import 'package:bible_app/user/user_database.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/pump_app.dart';

const _verse = Reference(Book.psalms, 23, 2);

Future<void> _tab(WidgetTester tester, String name) async {
  await tester.tap(find.widgetWithText(NavigationItem, name));
  await tester.pumpAndSettle();
}

Future<void> _press(WidgetTester tester, Pattern label) async {
  final button = find.bySemanticsLabel(label).first;
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

typedef _Open = Future<void> Function(WidgetTester, ProviderContainer);

/// Every screen and sheet of the app.
final _places = <String, _Open>{
  'Home': (tester, app) async {},
  'Search': (tester, app) => _press(tester, 'Search'),
  'Search results': (tester, app) async {
    await _press(tester, 'Search');
    await tester.enterText(find.byType(EditableText), 'shepherd');
    await tester.pumpAndSettle(const Duration(seconds: 1));
  },
  'Sources': (tester, app) async {
    await _press(tester, 'Profile and settings');
    app.read(routerProvider).go(AppRoutes.sources);
    await tester.pumpAndSettle();
  },
  'Privacy policy': (tester, app) async {
    await _press(tester, 'Profile and settings');
    app.read(routerProvider).go(AppRoutes.privacy);
    await tester.pumpAndSettle();
  },
  'Reminders': (tester, app) => _press(tester, 'Reminders'),
  'Thread': (tester, app) => _press(tester, RegExp('^One word')),
  'Progress': (tester, app) => _press(tester, RegExp('^Genesis, ')),
  'Reader': (tester, app) => _tab(tester, 'Read'),
  'Book picker': (tester, app) async {
    await _tab(tester, 'Read');
    await _press(tester, RegExp(r'^Psalm 23\sKJV'));
  },
  'Reading settings': (tester, app) async {
    await _tab(tester, 'Read');
    await _press(tester, 'Reading settings');
  },
  'Selected verse': (tester, app) async {
    await _tab(tester, 'Read');
    app.read(readerProvider.notifier).toggleVerse(_verse);
    await tester.pumpAndSettle();
  },
  'Compare': (tester, app) async {
    await _tab(tester, 'Read');
    app.read(readerProvider.notifier).toggleVerse(_verse);
    await tester.pumpAndSettle();
    await _press(tester, 'Compare');
  },
  'Listen': (tester, app) => _tab(tester, 'Listen'),
  'Voices': (tester, app) async {
    await _tab(tester, 'Listen');
    await _press(tester, 'Voices');
  },
  'Mine': (tester, app) => _tab(tester, 'Mine'),
  'Marked verses': (tester, app) async {
    await _tab(tester, 'Mine');
    await _press(tester, 'Notes, 1');
  },
  'Bibles': (tester, app) async {
    await _tab(tester, 'Mine');
    await _press(tester, RegExp(r'^Bible\s'));
  },
  'Order of marked verses': (tester, app) async {
    await _tab(tester, 'Mine');
    await _press(tester, 'Notes, 1');
    await _press(tester, RegExp('^Sort'));
  },
  'Backup': (tester, app) async {
    await _tab(tester, 'Mine');
    await _press(tester, RegExp('^Backup'));
  },
};

UserDatabase _user() {
  final user = UserDatabase.memory()
    ..recordProgress(const Reference(Book.psalms, 23))
    ..setHighlight(_verse, MarkColor.accent)
    ..setNote(const Reference(Book.john, 3, 16), 'Learn this');
  addTearDown(user.close);
  return user;
}

/// What a screen reader reads, one stop to a line.
List<String> _spoken(WidgetTester tester) => [
  for (final node in tester.semantics.simulatedAccessibilityTraversal())
    [
      node.label.replaceAll('\n', ' / '),
      if (node.value.isNotEmpty) '= ${node.value}',
      if (node.flagsCollection.isButton) '[button]',
      if (node.flagsCollection.isHeader) '[heading]',
    ].join(' '),
];

/// How far apart two colours are in brightness, as WCAG counts it.
double _contrast(Color a, Color b) {
  final (one, two) = (a.computeLuminance(), b.computeLuminance());
  return (max(one, two) + 0.05) / (min(one, two) + 0.05);
}

void main() {
  test('text stands out from what is behind it', () {
    for (final colors in [
      AppColors.amber,
      AppColors.green,
      AppColors.amberDay,
      AppColors.greenDay,
    ]) {
      for (final behind in [
        colors.background,
        colors.surface,
        colors.surface2,
        colors.accentTint,
      ]) {
        for (final text in [
          colors.text,
          colors.textDim,
          colors.textMuted,
          colors.accent,
        ]) {
          expect(_contrast(text, behind), greaterThan(4.5));
        }
      }
      expect(_contrast(colors.onAccent, colors.accent), greaterThan(4.5));
      for (final color in MarkColor.highlighters) {
        for (final text in [colors.text, colors.textDim, colors.textMuted]) {
          expect(
            _contrast(text, color.behindText(colors)),
            greaterThan(4.5),
            reason: color.name,
          );
        }
      }
      for (final color in MarkColor.values) {
        // Signs, and a tick on top of them.
        final ink = color.on(colors);
        expect(_contrast(ink, colors.background), greaterThan(3));
        expect(_contrast(colors.onAccent, ink), greaterThan(4.5));
      }
      for (final section in Section.values) {
        final color = sectionColor(section);
        if (colors.isDay) {
          final ink = colors.ink(color);
          expect(_contrast(ink, colors.background), greaterThan(4.5));
          expect(_contrast(const Color(0xFFFFFFFF), ink), greaterThan(4.5));
          continue;
        }
        // Brighter than the list of books, for tinted surfaces.
        final tile = Color.alphaBlend(
          color.withValues(alpha: 0.26),
          colors.surface,
        );
        for (final text in [
          sectionTextColor(section),
          colors.text,
          colors.textDim,
        ]) {
          expect(_contrast(text, tile), greaterThan(4.5), reason: section.name);
        }
        expect(_contrast(const Color(0xFF111214), color), greaterThan(4.5));
      }
    }
  });

  testWidgets('a screen reader comes to the bar before the endless text', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final app = await pumpApp(tester, user: _user());
    await _places['Selected verse']!(tester, app);
    final spoken = _spoken(tester);
    int at(String start) => spoken.indexWhere((line) => line.startsWith(start));
    expect(at('Reading settings'), isNonNegative);
    expect(at('Copy'), greaterThan(at('Reading settings')));
    expect(at('Verse '), greaterThan(at('Share')));
    handle.dispose();
  });

  testWidgets('labels are not joined, and no printed sign is read out', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final app = await pumpApp(tester, user: _user());
    await _places['Progress']!(tester, app);
    expect(
      _spoken(tester),
      containsAll(['Back [button]', 'Genesis [heading]']),
    );
    app.read(readerProvider.notifier).goTo(const Reference(Book.genesis, 1, 6));
    await _tab(tester, 'Read');
    expect(_spoken(tester).join(), contains('Verse 6. And God said'));
    expect(_spoken(tester).join(), isNot(contains('¶')));
    handle.dispose();
  });

  testWidgets('a verse can be chosen with the keyboard', (tester) async {
    final app = await pumpApp(tester, user: _user());
    await _tab(tester, 'Read');
    for (var i = 0; i < 40; i++) {
      if (app.read(readerProvider).selected != null) break;
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      final here = FocusManager.instance.primaryFocus?.context;
      if (here?.findAncestorWidgetOfExactType<VerseBlock>() == null) continue;
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
    }
    expect(app.read(readerProvider).selected, isNotNull);
  });

  for (final MapEntry(key: name, value: open) in _places.entries) {
    group(name, () {
      testWidgets('can be read, reached and tapped by everyone', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        final app = await pumpApp(tester, user: _user());
        await open(tester, app);
        final wrong = <String>[];
        for (final guideline in [
          iOSTapTargetGuideline,
          labeledTapTargetGuideline,
        ]) {
          final result = await guideline.evaluate(tester);
          wrong.addAll([
            // A verse is as tall as its text.
            for (final fault in (result.reason ?? '').split('SemanticsNode#'))
              if (fault.contains('actions:') &&
                  !fault.contains('label: "Verse '))
                fault,
          ]);
        }
        expect(wrong, isEmpty);
        handle.dispose();
      });

      testWidgets('fits text twice as large on a small phone', (tester) async {
        final app = await pumpApp(
          tester,
          user: _user(),
          size: const Size(320, 640),
          textScale: 2,
        );
        await open(tester, app);
        expect(tester.takeException(), isNull);
      });
    });
  }
}
