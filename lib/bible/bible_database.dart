import 'dart:convert';

import 'package:sqlite3/sqlite3.dart';

import 'book.dart';
import 'canon.dart';
import 'chapter.dart';
import 'reference.dart';

/// A verse that a search found, with where its [matches] start and end.
typedef SearchHit = ({Reference place, String text, List<(int, int)> matches});

/// The best [hits] of a search, out of [total].
class SearchResults {
  const SearchResults(this.total, this.hits);

  final int total;
  final List<SearchHit> hits;
}

/// Read-only access to one translation, built by `tool/build_bible_db.dart`.
class BibleDatabase {
  BibleDatabase.open(this.path)
    : _db = sqlite3.open(path, mode: OpenMode.readOnly) {
    _verses = _db.prepare(
      'SELECT verse, ${_isWorld ? 'last' : 'verse'} AS last, text, lines_json '
      'FROM verses WHERE id BETWEEN ? AND ? ORDER BY id',
      persistent: true,
    );
    _headings = _db.prepare(_headingsSql, persistent: true);
    // The last verse that starts here or before, as it may be joined with it.
    _single = _db.prepare(
      'SELECT ${_isWorld ? 'last' : 'verse'} AS last, text FROM verses '
      'WHERE id BETWEEN ? AND ? ORDER BY id DESC LIMIT 1',
      persistent: true,
    );
  }

  final String path;
  final Database _db;

  /// Only downloaded translations have joined verses and names of their own
  /// for the books. They say so with their version.
  late final bool _isWorld = _db.userVersion >= 2;

  late final PreparedStatement _verses;
  late final PreparedStatement _headings;
  late final PreparedStatement _single;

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
            row['last'] as int,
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
    final before = _single.select([
      verseId(place.book, place.chapter, 0),
      verseId(place.book, place.chapter, place.verse!),
    ]).firstOrNull;
    if (before == null || before['last'] as int < place.verse!) return null;
    return before['text'] as String;
  }

  /// Verses that hold every one of [words], best first. The last word may be
  /// unfinished.
  SearchResults search(String words, {int limit = 100}) {
    if (_unspaced.hasMatch(words)) return _searchLetters(words.trim(), limit);
    // Quoted, so that nothing typed is taken for FTS5 syntax.
    final quoted = [
      for (final word in words.replaceAll('"', ' ').split(RegExp(r'\s+')))
        if (word.contains(_letterOrDigit)) '"$word"',
    ];
    if (quoted.isEmpty) return const SearchResults(0, []);
    final query = '${quoted.join(' ')}*';
    final total = _db.select(
      'SELECT count(*) AS n FROM verses_fts WHERE verses_fts MATCH ?',
      [query],
    );
    return SearchResults(total.single['n'] as int, [
      for (final row in _db.select(
        'SELECT rowid, highlight(verses_fts, 0, char(2), char(3)) AS text '
        'FROM verses_fts WHERE verses_fts MATCH ? ORDER BY rank LIMIT ?',
        [query, limit],
      ))
        _hit(row['rowid'] as int, row['text'] as String),
    ]);
  }

  /// Scripts that write no spaces between words: Chinese, Japanese, Thai, Lao,
  /// Burmese, Khmer and Tibetan.
  static final _unspaced = RegExp(
    r'[\p{Script=Han}\p{Script=Hiragana}\p{Script=Katakana}\p{Script=Thai}'
    r'\p{Script=Lao}\p{Script=Myanmar}\p{Script=Khmer}\p{Script=Tibetan}]',
    unicode: true,
  );

  /// Without words to look up, every verse is read through, in Bible order.
  SearchResults _searchLetters(String letters, int limit) {
    final rows = _db.select(
      'SELECT id, text FROM verses WHERE instr(text, ?) > 0 ORDER BY id',
      [letters],
    );
    return SearchResults(rows.length, [
      for (final row in rows.take(limit))
        _hit(
          row['id'] as int,
          (row['text'] as String).replaceAll(letters, '\x02$letters\x03'),
        ),
    ]);
  }

  static final _letterOrDigit = RegExp(r'[\p{L}\p{N}]', unicode: true);

  /// [marked] has each match between the characters 2 and 3.
  static SearchHit _hit(int id, String marked) {
    final text = StringBuffer();
    final matches = <(int, int)>[];
    var start = 0;
    var from = 0;
    for (var i = 0; i < marked.length; i++) {
      final unit = marked.codeUnitAt(i);
      if (unit != 2 && unit != 3) continue;
      text.write(marked.substring(from, i));
      from = i + 1;
      if (unit == 2) {
        start = text.length;
      } else {
        matches.add((start, text.length));
      }
    }
    text.write(marked.substring(from));
    return (
      place: Reference(
        Book.values[id ~/ 1000000 - 1],
        id ~/ 1000 % 1000,
        id % 1000,
      ),
      text: '$text',
      matches: matches,
    );
  }

  /// Number of verses in every chapter, in canonical order. 0 for a chapter
  /// that the translation does not have.
  late final List<int> verseCounts = () {
    final counts = List.filled(Canon.chapterCount, 0);
    for (final row in _db.select(
      'SELECT book_id, chapter, count(*) AS n FROM verses '
      'GROUP BY book_id, chapter',
    )) {
      final book = Book.values[(row['book_id'] as int) - 1];
      counts[Canon.indexOf(Reference(book, row['chapter'] as int))] =
          row['n'] as int;
    }
    return counts;
  }();

  bool has(Book book) => Iterable.generate(
    book.chapterCount,
    (i) => verseCount(Reference(book, i + 1)),
  ).any((count) => count > 0);

  /// The chapter itself, or the nearest one after it that has text.
  Reference nearest(Reference place) {
    if (verseCount(place) > 0) return place;
    final from = Canon.indexOf(place);
    var next = verseCounts.indexWhere((count) => count > 0, from);
    if (next < 0) next = verseCounts.lastIndexWhere((count) => count > 0);
    return Canon.chapterAt(next);
  }

  /// What the translation itself calls its books.
  late final Map<Book, String> bookNames = {
    if (_isWorld)
      for (final row in _db.select('SELECT id, name FROM books'))
        Book.values[(row['id'] as int) - 1]: row['name'] as String,
  };

  int verseCount(Reference chapter) => verseCounts[Canon.indexOf(chapter)];

  void close() {
    // SQLite keeps the file open for as long as a statement exists.
    _verses.close();
    _headings.close();
    _single.close();
    _db.close();
  }

  /// `lines_json` is a list of `[start offset, level]` pairs into the text, or
  /// null for a verse that is a single run of prose.
  static Verse _verse(int number, int last, String text, String? linesJson) {
    if (linesJson == null) {
      return Verse(
        number: number,
        last: last,
        text: text,
        lines: [VerseLine(text)],
      );
    }
    final breaks = [
      for (final pair in jsonDecode(linesJson) as List<Object?>)
        (pair! as List<Object?>).cast<int>(),
    ];
    return Verse(
      number: number,
      last: last,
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
