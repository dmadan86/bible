import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bible/bible_database.dart';
import '../bible/canon.dart';
import '../bible/chapter.dart';
import '../bible/reference.dart';
import '../settings/settings.dart';
import '../user/verse_marks.dart';
import 'reader_controller.dart';
import 'verse_block.dart';

/// Builds the rows of the text, reading chapters from the database on demand.
class ChapterRows {
  ChapterRows(this.database);

  static const _cacheSize = 8;

  final BibleDatabase database;
  final _cache = <int, Chapter>{};

  Chapter chapter(int index) {
    final cached = _cache.remove(index);
    if (cached != null) return _cache[index] = cached;
    if (_cache.length >= _cacheSize) _cache.remove(_cache.keys.first);
    final place = Canon.chapterAt(index);
    return _cache[index] = database.chapter(place.book, place.chapter);
  }

  /// Position of a verse in its chapter, or of the first one when [place] names
  /// no verse. Some translations leave verses out, so numbers can have gaps.
  int positionOf(Reference place) {
    final verses = chapter(Canon.indexOf(place)).verses;
    final position = verses.indexWhere((v) => v.number >= (place.verse ?? 1));
    return position < 0 ? verses.length - 1 : position;
  }

  /// The verse at [position] of a chapter, with the headings around it.
  Widget verse(int chapterIndex, int position) {
    return _VerseRow(
      place: Canon.chapterAt(chapterIndex),
      chapter: chapter(chapterIndex),
      position: position,
    );
  }
}

class _VerseRow extends ConsumerWidget {
  const _VerseRow({
    required this.place,
    required this.chapter,
    required this.position,
  });

  final Reference place;
  final Chapter chapter;
  final int position;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final verse = chapter.verses[position];
    final reference = Reference(place.book, place.chapter, verse.number);
    final isLast = position == chapter.verses.length - 1;
    final selected = ref.watch(
      readerProvider.select((state) => state.selected == reference),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final heading in chapter.headings)
            if (heading.offset == 0 && heading.verse == verse.number)
              _outside(heading),
          VerseBlock(
            verse: verse,
            textSize: ref
                .watch(settingsProvider.select((s) => s.textSize))
                .toDouble(),
            headings: [
              for (final heading in chapter.headings)
                if (heading.offset > 0 && heading.verse == verse.number)
                  heading,
            ],
            selected: selected,
            marks: ref.watch(
              marksProvider.select(
                (marks) => marks[reference] ?? VerseMarks.none,
              ),
            ),
            onTap: () {
              ref.read(readerProvider.notifier).toggleVerse(reference);
              // The action bar takes room at the bottom. Keep the verse above.
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!context.mounted) return;
                Scrollable.ensureVisible(
                  context,
                  alignmentPolicy:
                      ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
                );
              });
            },
          ),
          if (isLast)
            for (final heading in chapter.headings)
              if (heading.verse > verse.number) _outside(heading),
        ],
      ),
    );
  }

  Widget _outside(Heading heading) => Padding(
    padding: EdgeInsets.fromLTRB(
      VerseBlock.bleed,
      // Room above a heading that interrupts the chapter.
      position > 0 ? 14 : 0,
      VerseBlock.bleed,
      0,
    ),
    child: HeadingText(heading),
  );
}
