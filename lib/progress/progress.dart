import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';

import '../bible/book.dart';
import '../bible/reference.dart';
import '../user/user_database.dart';
import 'chapter_read.dart';

/// What has been read or heard of every chapter that was begun.
class ChaptersRead extends Notifier<Map<Reference, ChapterRead>> {
  @override
  Map<Reference, ChapterRead> build() =>
      ref.watch(userDatabaseProvider).chaptersRead();

  /// Adds [verses] of a chapter that has [count] of them.
  void add(Reference chapter, Set<int> verses, {required int count}) {
    final before = state[chapter];
    if (before != null && before.verses.containsAll(verses)) return;
    final now = ChapterRead(verses, count);
    final after = before == null ? now : before.joinedWith(now);
    ref.read(userDatabaseProvider).setChapterRead(chapter, after);
    state = {...state, chapter: after};
  }
}

final chaptersReadProvider =
    NotifierProvider<ChaptersRead, Map<Reference, ChapterRead>>(
      ChaptersRead.new,
    );

/// How far the reader is through some books.
@immutable
class Progress {
  const Progress({
    required this.whole,
    required this.chapters,
    required this.part,
  });

  factory Progress.of(Iterable<Book> books, Map<Reference, ChapterRead> read) {
    var whole = 0;
    var chapters = 0;
    var parts = 0.0;
    for (final book in books) {
      chapters += book.chapterCount;
      for (var chapter = 1; chapter <= book.chapterCount; chapter++) {
        final found = read[Reference(book, chapter)];
        if (found == null) continue;
        parts += found.part;
        if (found.isWhole) whole++;
      }
    }
    return Progress(whole: whole, chapters: chapters, part: parts / chapters);
  }

  /// Chapters read to the end.
  final int whole;
  final int chapters;

  /// From 0 to 1. Counts what was read of chapters that are not finished.
  final double part;

  /// Rounded so that a start shows, and only the end is 100.
  String get percent => switch (part * 100) {
    0 => '0%',
    < 1 => '<1%',
    _ when whole == chapters => '100%',
    final percent => '${percent.floor().clamp(1, 99)}%',
  };

  String get inChapters => '$whole of $chapters';
}

extension SectionBooks on Section {
  String get title => switch (this) {
    Section.law => 'Law',
    Section.history => 'History',
    Section.poetry => 'Poetry',
    Section.prophet => 'Prophets',
    Section.gospel => 'Gospels',
    Section.acts => 'Acts',
    Section.letter => 'Letters',
    Section.revelation => 'Revelation',
  };

  Iterable<Book> get books => Book.values.where((b) => b.section == this);

  bool get isOldTestament => index < Section.gospel.index;
}
