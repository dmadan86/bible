import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:sqlite3/sqlite3.dart';

import 'src/links_parser.dart';
import 'src/sources.dart';

const _output = 'assets/links';

/// Builds the database of links between verses, plus its manifest.
///
/// Run `dart run tool/download_sources.dart` first, then
/// `dart run tool/build_links_db.dart`, both from the project root.
void main() {
  final zipName = linksUrl.pathSegments.last;
  final zipBytes = File('$sourceDirectory/$zipName').readAsBytesSync();
  final download =
      (jsonDecode(File('$sourceDirectory/downloads.json').readAsStringSync())
              as Map<String, Object?>)[zipName]!
          as Map<String, Object?>;
  if ('${sha256.convert(zipBytes)}' != download['sha256']) {
    throw StateError('$zipName does not match its recorded checksum');
  }

  final lines = const LineSplitter().convert(
    utf8.decode(
      ZipDecoder()
          .decodeBytes(zipBytes)
          .firstWhere((file) => file.name == 'cross_references.txt')
          .content,
    ),
  );
  // "From Verse  To Verse  Votes  #www.openbible.info CC-BY 2026-12-21"
  final edition = RegExp(r'CC-BY (\d{4}-\d{2}-\d{2})')
      .firstMatch(lines.first)?[1];
  if (edition == null) {
    throw StateError('The licence line has changed: ${lines.first}');
  }

  final links = parseLinks(lines);
  Directory(_output).createSync(recursive: true);
  final file = File('$_output/links.sqlite');
  writeLinks(file, links);
  stdout.writeln(
    '${links.length} links, '
    '${(file.lengthSync() / 1e6).toStringAsFixed(1)} MB',
  );

  final manifest = {
    'version': 1,
    'name': 'Cross references from OpenBible.info',
    'edition': edition,
    'licence': 'Creative Commons Attribution 4.0',
    'licence_url': 'https://creativecommons.org/licenses/by/4.0/',
    'details_url': 'https://www.openbible.info/labs/cross-references/',
    'changes':
        'Links with no positive votes are left out. Verses are stored under '
        'this app\'s own numbers.',
    'links': links.length,
    'sha256': '${sha256.convert(file.readAsBytesSync())}',
    'source': download,
  };
  File('$_output/manifest.json').writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(manifest)}\n',
  );
}

void writeLinks(File file, List<ParsedLink> links) {
  if (file.existsSync()) file.deleteSync();
  final db = sqlite3.open(file.path);
  try {
    db.execute('''
      PRAGMA journal_mode = OFF;
      PRAGMA user_version = 1;
      BEGIN;
      CREATE TABLE links (
        from_verse INTEGER NOT NULL, -- verse ids, as in the Bible databases
        rank INTEGER NOT NULL,       -- 0 is the strongest link of the verse
        to_verse INTEGER NOT NULL,
        to_end INTEGER NOT NULL,     -- last verse, when the link is a passage
        votes INTEGER NOT NULL,
        PRIMARY KEY (from_verse, rank)
      ) WITHOUT ROWID;
    ''');
    final insert = db.prepare('INSERT INTO links VALUES (?, ?, ?, ?, ?)');
    var rank = 0;
    int? previous;
    for (final link in links) {
      rank = link.from == previous ? rank + 1 : 0;
      previous = link.from;
      insert.execute([link.from, rank, link.to, link.toEnd, link.votes]);
    }
    insert.close();
    db.execute('COMMIT; VACUUM;');
  } finally {
    db.close();
  }
}
