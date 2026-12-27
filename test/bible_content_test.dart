import 'dart:convert';
import 'dart:io';

import 'package:bible_app/bible/bible_database.dart';
import 'package:bible_app/bible/book.dart';
import 'package:bible_app/bible/canon.dart';
import 'package:bible_app/bible/chapter.dart';
import 'package:bible_app/bible/reference.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

/// Checks the databases and seed files that ship in the app.
void main() {
  final manifest = jsonDecode(
    File('assets/bible/manifest.json').readAsStringSync(),
  ) as Map<String, Object?>;
  final translations = (manifest['translations']! as List<Object?>)
      .cast<Map<String, Object?>>();

  for (final translation in translations) {
    final id = translation['id']! as String;
    final path = 'assets/bible/$id.sqlite';

    group(id, () {
      late BibleDatabase bible;
      setUpAll(() => bible = BibleDatabase.open(path));
      tearDownAll(() => bible.close());

      test('file is the one the manifest describes', () {
        final bytes = File(path).readAsBytesSync();
        expect('${sha256.convert(bytes)}', translation['sha256']);
      });

      test('has every chapter of the canon', () {
        expect(bible.verseCounts, hasLength(1189));
        expect(
          bible.verseCounts.reduce((a, b) => a + b),
          translation['verses'],
        );
      });

      test('every line adds up to its verse and no markup is left', () {
        for (var i = 0; i < Canon.chapterCount; i++) {
          final place = Canon.chapterAt(i);
          final chapter = bible.chapter(place.book, place.chapter);
          for (final verse in chapter.verses) {
            final where = '$id $place.${verse.number}';
            expect(verse.text, isNot(matches(r'[\\|]|  ')), reason: where);
            expect(
              verse.lines.map((line) => line.text).join(' '),
              verse.text,
              reason: where,
            );
          }
          for (final heading in chapter.headings.where((h) => h.offset > 0)) {
            final verse = chapter.verses.singleWhere(
              (v) => v.number == heading.verse,
            );
            expect(
              verse.lines.map((line) => line.start),
              contains(heading.offset),
              reason: '$id $place heading "${heading.text}"',
            );
          }
        }
      });

      test('full-text index answers', () {
        final db = sqlite3.open(path, mode: OpenMode.readOnly);
        addTearDown(db.close);
        final hits = db.select(
          'SELECT rowid FROM verses_fts WHERE verses_fts MATCH ?',
          ['shepherd'],
        );
        expect(
          hits.map((row) => row['rowid']),
          contains(BibleDatabase.verseId(Book.psalms, 23, 1)),
        );
      });
    });
  }

  test('King James Version has its 31,102 verses and keeps its title', () {
    final kjv = BibleDatabase.open('assets/bible/kjv.sqlite');
    addTearDown(kjv.close);
    expect(kjv.verseCounts.reduce((a, b) => a + b), 31102);
    final psalm = kjv.chapter(Book.psalms, 23);
    expect(
      psalm.verses.first.text,
      'The LORD is my shepherd; I shall not want.',
    );
    expect(psalm.headings.single.kind, HeadingKind.title);
    expect(psalm.headings.single.text, 'A Psalm of David.');
  });

  group('seed content agrees with the text', () {
    late BibleDatabase kjv;
    setUpAll(() => kjv = BibleDatabase.open('assets/bible/kjv.sqlite'));
    tearDownAll(() => kjv.close());

    List<Map<String, Object?>> read(String name, String list, String items) {
      final json = jsonDecode(
        File('assets/content/$name.json').readAsStringSync(),
      ) as Map<String, Object?>;
      return [
        for (final entry in json[list]! as List<Object?>)
          ...((entry! as Map<String, Object?>)[items]! as List<Object?>)
              .cast<Map<String, Object?>>(),
      ];
    }

    test('collections name real chapters with the right verse counts', () {
      for (final item in read('collections', 'collections', 'items')) {
        final place = Reference.tryParse(item['ref']! as String)!;
        expect(
          kjv.chapter(place.book, place.chapter).verses,
          hasLength(item['verses']! as int),
          reason: '$place',
        );
      }
    });

    test('thread snippets are quoted from the King James Version', () {
      for (final item in read('threads', 'threads', 'places')) {
        final place = Reference.tryParse(item['ref']! as String)!;
        expect(place.title.replaceFirst('Psalms', 'Psalm'), item['name']);
        final text = kjv
            .chapter(place.book, place.chapter)
            .verses
            .singleWhere((verse) => verse.number == place.verse)
            .text;
        for (final part in (item['snippet']! as String).split(' … ')) {
          expect(text, contains(part), reason: '$place');
        }
      }
    });
  });
}
