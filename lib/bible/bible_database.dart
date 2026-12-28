import 'dart:convert';

import 'package:sqlite3/sqlite3.dart';

import 'book.dart';
import 'canon.dart';
import 'chapter.dart';
import 'reference.dart';

/// Read-only access to one translation, built by `tool/build_bible_db.dart`.
class BibleDatabase {
  BibleDatabase.open(String path)
    : _db = sqlite3.open(path, mode: OpenMode.readOnly) {
    _verses = _db.prepare(_versesSql, persistent: true);
    _headings = _db.prepare(_headingsSql, persistent: true);
  }

  final Database _db;

  late final PreparedStatement _verses;
  late final PreparedStatement _headings;

  static const _versesSql =
      'SELECT verse, text, lines_json FROM verses WHERE id BETWEEN ? AND ? '
      'ORDER BY id';
  static const _headingsSql =
      'SELECT verse, char_offset, kind, text FROM headings '
      'WHERE book_id = ? AND chapter = ? ORDER BY id';

  /// Row id of a verse. Sorts in reading order.
  static int verseId(Book book, int chapter, int verse) =>
      book.number * 1000000 + chapter * 1000 + verse;

  Chapter chapter(Book book, int chapter) {
    return Chapter(
      verses: [
        for (final row in _verses.select([
          verseId(book, chapter, 0),
          verseId(book, chapter, 999),
        ]))
          _verse(
            row['verse'] as int,
            row['text'] as String,
            row['lines_json'] as String?,
          ),
      ],
      headings: [
        for (final row in _headings.select([book.number, chapter]))
          Heading(
            verse: row['verse'] as int,
            offset: row['char_offset'] as int,
            kind: HeadingKind.values.byName(row['kind'] as String),
            text: row['text'] as String,
          ),
      ],
    );
  }

  /// The words of one verse, or null when this translation leaves it out.
  String? verseText(Reference place) {
    final rows = _db.select('SELECT text FROM verses WHERE id = ?', [
      verseId(place.book, place.chapter, place.verse!),
    ]);
    return rows.isEmpty ? null : rows.single['text'] as String;
  }

  /// Number of verses in every chapter, in canonical order.
  late final List<int> verseCounts = [
    for (final row in _db.select(
      'SELECT count(*) AS n FROM verses GROUP BY book_id, chapter '
      'ORDER BY book_id, chapter',
    ))
      row['n'] as int,
  ];

  int verseCount(Reference chapter) => verseCounts[Canon.indexOf(chapter)];

  void close() {
    // SQLite keeps the file open for as long as a statement exists.
    _verses.close();
    _headings.close();
    _db.close();
  }

  /// `lines_json` is a list of `[start offset, level]` pairs into the text, or
  /// null for a verse that is a single run of prose.
  static Verse _verse(int number, String text, String? linesJson) {
    if (linesJson == null) {
      return Verse(number: number, text: text, lines: [VerseLine(text)]);
    }
    final breaks = [
      for (final pair in jsonDecode(linesJson) as List<Object?>)
        (pair! as List<Object?>).cast<int>(),
    ];
    return Verse(
      number: number,
      text: text,
      lines: [
        for (final (i, [start, level]) in breaks.indexed)
          VerseLine(
            text
                .substring(
                  start,
                  i + 1 < breaks.length ? breaks[i + 1][0] : text.length,
                )
                .trimRight(),
            start: start,
            level: level,
          ),
      ],
    );
  }
}
