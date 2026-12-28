import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:bible_app/bible/bible_database.dart';
import 'package:bible_app/bible/book.dart';
import 'package:bible_app/bible/chapter.dart';
import 'package:crypto/crypto.dart';
import 'package:sqlite3/sqlite3.dart';

import 'src/sources.dart';
import 'src/usfm_parser.dart';

const _output = 'assets/bible';

/// Builds one SQLite file per translation, plus the manifest the app reads.
///
/// Run `dart run tool/download_sources.dart` first, then
/// `dart run tool/build_bible_db.dart`, both from the project root.
void main() {
  final downloads = jsonDecode(
    File('$sourceDirectory/downloads.json').readAsStringSync(),
  ) as Map<String, Object?>;
  Directory(_output).createSync(recursive: true);

  final translations = <Map<String, Object?>>[];
  for (final source in sources) {
    final zipName = source.url.pathSegments.last;
    final zipBytes = File('$sourceDirectory/$zipName').readAsBytesSync();
    final download = downloads[zipName]! as Map<String, Object?>;
    if ('${sha256.convert(zipBytes)}' != download['sha256']) {
      throw StateError('$zipName does not match its recorded checksum');
    }

    final books = parseArchive(zipBytes);
    _checkAgainstPlainText(source, books);

    final file = File('$_output/${source.id}.sqlite');
    writeDatabase(file, books);
    final verseCount = books.fold(0, (sum, book) => sum + book.verses.length);
    stdout.writeln(
      '${source.abbreviation}: $verseCount verses, '
      '${(file.lengthSync() / 1e6).toStringAsFixed(1)} MB',
    );
    translations.add({
      'id': source.id,
      'abbreviation': source.abbreviation,
      'name': source.name,
      'licence': source.licence,
      'details_url': '${source.detailsUrl}',
      'verses': verseCount,
      'sha256': '${sha256.convert(file.readAsBytesSync())}',
      'source': download,
    });
  }

  File('$_output/manifest.json').writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert({'version': 1, 'translations': translations})}\n',
  );
}

/// Parses every canonical book in a USFM archive, in canonical order.
List<ParsedBook> parseArchive(List<int> zipBytes) {
  final parsed = <Book, ParsedBook>{};
  for (final file in ZipDecoder().decodeBytes(zipBytes)) {
    if (!file.name.endsWith('.usfm')) continue;
    final text = utf8.decode(file.content);
    final code = RegExp(r'\\id (\w{3})').firstMatch(text)?[1];
    final book = code == null ? null : Book.fromCode(code);
    if (book == null) continue; // Preface and glossary.
    parsed[book] = parseUsfm(text);
  }
  return [
    for (final book in Book.values)
      switch (parsed[book]) {
        null => throw StateError('${book.title} is missing'),
        final result when result.chapterCount != book.chapterCount =>
          throw StateError('${book.title} has ${result.chapterCount} chapters'),
        final result => result,
      },
  ];
}

/// Compares every verse with the plain-text edition that eBible.org makes from
/// the same translation with its own software.
void _checkAgainstPlainText(Source source, List<ParsedBook> books) {
  // Its book codes differ from USFM for a few books, so go by order.
  final name = source.plainTextUrl.pathSegments.last;
  final archive = ZipDecoder().decodeBytes(
    File('$sourceDirectory/$name').readAsBytesSync(),
  );
  final lines = const LineSplitter().convert(
    utf8.decode(
      archive.firstWhere((file) => file.name.endsWith('_vpl.txt')).content,
    ),
  );
  final pattern = RegExp(r'^(\w{3}) (\d+):(\d+) (.*)$');
  final expected = <(int, int, int), String>{};
  final byChapter = <(int, int), StringBuffer>{};
  String? code;
  var bookNumber = 0;
  for (final line in lines) {
    final match = pattern.firstMatch(line.replaceFirst('\uFEFF', '').trim());
    if (match == null) continue;
    if (match[1] != code) {
      code = match[1];
      bookNumber++;
    }
    final key = (bookNumber, int.parse(match[2]!), int.parse(match[3]!));
    expected[key] = _loose(match[4]!);
    byChapter
        .putIfAbsent((key.$1, key.$2), StringBuffer.new)
        .write(expected[key]);
  }

  final problems = <String>[];
  for (final (i, book) in books.indexed) {
    for (var chapter = 1; chapter <= book.chapterCount; chapter++) {
      final verses = book.verses.where((verse) => verse.chapter == chapter);
      for (final verse in verses) {
        final plain = expected[(i + 1, chapter, verse.verse)] ?? '';
        final hasInlineText = _inlined(
          book,
          chapter,
          verse.verse,
        ).any((heading) => heading.offset > 0);
        if (!hasInlineText && !plain.contains(_loose(verse.text))) {
          problems.add('${book.code} $chapter:${verse.verse} wording');
        }
      }
      final ours = StringBuffer();
      for (final verse in verses) {
        var from = 0;
        for (final heading in _inlined(book, chapter, verse.verse)) {
          ours
            ..write(verse.text.substring(from, heading.offset))
            ..write(heading.text);
          from = heading.offset;
        }
        ours.write(verse.text.substring(from));
      }
      ours.writeAll([
        for (final heading in _inlined(book, chapter, verses.last.verse + 1))
          heading.text,
      ]);
      final plain = byChapter[(i + 1, chapter)]?.toString();
      if (plain != _loose('$ours')) problems.add('${book.code} $chapter text');
    }
  }
  final verseCount = books.fold(0, (sum, book) => sum + book.verses.length);
  final expectedCount = expected.values.where((text) => text.isNotEmpty).length;
  if (verseCount != expectedCount) {
    problems.add('$verseCount verses, expected $expectedCount');
  }
  if (problems.isNotEmpty) {
    throw StateError(
      '${source.abbreviation} differs from the plain text in '
      '${problems.length} places: ${problems.take(20).join(', ')}',
    );
  }
}

/// Headings that the plain text runs into the words of a verse: psalm titles,
/// and labels that fall in the middle of a verse.
Iterable<ParsedHeading> _inlined(ParsedBook book, int chapter, int verse) =>
    book.headings.where(
      (heading) =>
          heading.chapter == chapter &&
          heading.verse == verse &&
          (heading.kind == HeadingKind.title ||
              heading.kind == HeadingKind.speaker && heading.offset > 0),
    );

/// Drops the brackets the plain text puts around added words, and spacing.
String _loose(String text) => text.replaceAll(RegExp(r'[\[\]\s]'), '');

/// Writes one translation. One for the [world] is downloaded by the app, which
/// makes the index for the search itself. It has two things more: where joined
/// verses end, and what the translation calls its books.
void writeDatabase(File file, List<ParsedBook> books, {bool world = false}) {
  if (file.existsSync()) file.deleteSync();
  final db = sqlite3.open(file.path);
  try {
    db.execute('''
      PRAGMA journal_mode = OFF;
      PRAGMA user_version = ${world ? 2 : 1};
      BEGIN;
      CREATE TABLE books (
        id INTEGER PRIMARY KEY,
        usfm_code TEXT NOT NULL UNIQUE,
        name TEXT NOT NULL,
        section TEXT NOT NULL,
        chapter_count INTEGER NOT NULL
      );
      CREATE TABLE verses (
        id INTEGER PRIMARY KEY, -- book_id * 1000000 + chapter * 1000 + verse
        book_id INTEGER NOT NULL REFERENCES books (id),
        chapter INTEGER NOT NULL,
        verse INTEGER NOT NULL,
        text TEXT NOT NULL,
        lines_json TEXT${world ? ', last INTEGER NOT NULL' : ''}
      );
      CREATE TABLE headings (
        id INTEGER PRIMARY KEY,
        book_id INTEGER NOT NULL REFERENCES books (id),
        chapter INTEGER NOT NULL,
        verse INTEGER NOT NULL,
        char_offset INTEGER NOT NULL,
        kind TEXT NOT NULL,
        text TEXT NOT NULL
      );
      ${world ? '' : '''
      CREATE VIRTUAL TABLE verses_fts USING fts5 (
        text, content = 'verses', content_rowid = 'id'
      );'''}
    ''');
    final insertBook = db.prepare('INSERT INTO books VALUES (?, ?, ?, ?, ?)');
    final insertVerse = db.prepare(
      'INSERT INTO verses VALUES (?, ?, ?, ?, ?, ?${world ? ', ?' : ''})',
    );
    final insertHeading = db.prepare(
      'INSERT INTO headings (book_id, chapter, verse, char_offset, kind, text) '
      'VALUES (?, ?, ?, ?, ?, ?)',
    );
    for (final parsed in books) {
      final book = Book.fromCode(parsed.code)!;
      insertBook.execute([
        book.number,
        book.code,
        if (world) parsed.name ?? book.title else book.title,
        book.section.name,
        book.chapterCount,
      ]);
      for (final verse in parsed.verses) {
        insertVerse.execute([
          BibleDatabase.verseId(book, verse.chapter, verse.verse),
          book.number,
          verse.chapter,
          verse.verse,
          verse.text,
          if (verse.isPlainProse)
            null
          else
            jsonEncode([
              for (final (offset, level) in verse.lines) [offset, level],
            ]),
          if (world) verse.last,
        ]);
      }
      for (final heading in parsed.headings) {
        insertHeading.execute([
          book.number,
          heading.chapter,
          heading.verse,
          heading.offset,
          heading.kind.name,
          heading.text,
        ]);
      }
    }
    db.execute('''
      CREATE INDEX headings_by_chapter ON headings (book_id, chapter);
      ${world ? '' : '''
      INSERT INTO verses_fts (verses_fts) VALUES ('rebuild');
      INSERT INTO verses_fts (verses_fts) VALUES ('optimize');'''}
      COMMIT;
      VACUUM;
    ''');
  } finally {
    db.close();
  }
}
