import 'dart:convert';
import 'dart:io';

import 'package:bible_app/bible/bible_database.dart';
import 'package:bible_app/bible/book.dart';
import 'package:bible_app/bible/reference.dart';
import 'package:bible_app/links/link_database.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import '../tool/src/links_parser.dart';

void main() {
  int id(String place) {
    final reference = Reference.tryParse(place)!;
    return BibleDatabase.verseId(
      reference.book,
      reference.chapter,
      reference.verse!,
    );
  }

  group('reading the OpenBible.info file', () {
    List<ParsedLink> parse(List<String> rows) =>
        parseLinks(['From Verse\tTo Verse\tVotes\t#', ...rows]);

    test('reads verses and passages, also across books', () {
      final links = parse([
        'Ps.23.1\tJohn.10.27-John.10.30\t282',
        'Gen.1.1\tMal.4.6-Matt.1.1\t3',
      ]);
      expect(links.first.from, id('GEN.1.1'));
      expect(links.first.to, id('MAL.4.6'));
      expect(links.first.toEnd, id('MAT.1.1'));
      expect(links.last.to, id('JHN.10.27'));
      expect(links.last.toEnd, id('JHN.10.30'));
      expect(links.last.votes, 282);
    });

    test('puts the strongest link of a verse first', () {
      final links = parse([
        'Ps.23.1\tRev.7.17\t5',
        'Ps.23.1\tIsa.40.11\t9',
        'Ps.23.1\tGen.1.1\t5',
      ]);
      expect(links.map((link) => link.to), [
        id('ISA.40.11'),
        id('GEN.1.1'),
        id('REV.7.17'),
      ]);
    });

    test('leaves out links voted down to zero or less', () {
      expect(parse(['Ps.1.1\tPs.1.2\t0', 'Ps.1.1\tPs.1.3\t-4']), isEmpty);
    });

    test('counts 3 John 15 as the end of verse 14', () {
      final link = parse(['3John.1.15\tGen.1.1\t2']).single;
      expect(link.from, id('3JN.1.14'));
    });

    test('stops at a book it does not know', () {
      expect(() => parse(['Tob.1.1\tGen.1.1\t2']), throwsFormatException);
    });
  });

  group('bundled links', () {
    const path = 'assets/links/links.sqlite';
    final manifest = jsonDecode(
      File('assets/links/manifest.json').readAsStringSync(),
    ) as Map<String, Object?>;

    test('file is the one the manifest describes', () {
      expect(
        '${sha256.convert(File(path).readAsBytesSync())}',
        manifest['sha256'],
      );
    });

    test('every link starts and ends at a verse of the King James', () {
      final db = sqlite3.open(path, mode: OpenMode.readOnly)
        ..execute("ATTACH 'assets/bible/kjv.sqlite' AS kjv");
      addTearDown(db.close);
      int count(String sql) => db.select(sql).single.values.single! as int;
      expect(count('SELECT count(*) FROM links'), manifest['links']);
      for (final column in ['from_verse', 'to_verse', 'to_end']) {
        expect(
          count(
            'SELECT count(*) FROM links '
            'WHERE $column NOT IN (SELECT id FROM kjv.verses)',
          ),
          0,
          reason: column,
        );
      }
      expect(count('SELECT count(*) FROM links WHERE to_end < to_verse'), 0);
    });

    test('Psalm 23:1 leads where readers voted', () {
      final db = sqlite3.open(path, mode: OpenMode.readOnly);
      addTearDown(db.close);
      final rows = db.select(
        'SELECT to_verse, votes FROM links WHERE from_verse = ? '
        'ORDER BY rank LIMIT 3',
        [id('PSA.23.1')],
      );
      expect(rows.map((row) => row.values), [
        [id('PHP.4.19'), 453],
        [id('JHN.10.11'), 389],
        [id('ISA.40.11'), 289],
      ]);
    });

    test('chapters are ranked by all their votes, without the source', () {
      final links = LinkDatabase.open(path);
      addTearDown(links.close);
      const psalm = Reference(Book.psalms, 23);
      final chapters = links.chaptersFrom(psalm);
      expect(chapters, hasLength(10));
      expect(chapters.first.chapter, const Reference(Book.john, 10));
      expect(chapters.first.strongest, const Reference(Book.john, 10, 11));
      expect(chapters.map((c) => c.chapter), isNot(contains(psalm)));
      expect(chapters.map((c) => c.chapter).toSet(), hasLength(10));
      final votes = [for (final c in chapters) c.votes];
      expect(votes, [...votes]..sort((a, b) => b.compareTo(a)));
    });
  });
}
