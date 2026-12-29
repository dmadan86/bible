import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive.dart';
import 'package:bible_app/bible/book.dart';
import 'package:crypto/crypto.dart';

import 'build_bible_db.dart' show writeDatabase;
import 'src/usfm_parser.dart';
import 'src/world.dart';

const _folder = 'build/sources/world';
const _output = 'build/world';
const _catalogue = 'assets/bible/world.json';

/// Converts every free translation in [_folder] and compares it with the plain
/// text that eBible.org makes from the same source. Those that match are packed
/// into [_output], ready to be put online, and listed in [_catalogue]. The
/// others are not offered in the app. `report.json` says why.
///
/// Run `dart run tool/download_world.dart` first, then
/// `dart run tool/build_world.dart`, both from the project root. With ids after
/// it, it only checks those.
Future<void> main(List<String> only) async {
  final rows = [
    for (final row in readCatalogue(File('$_folder/translations.csv')))
      if (isFree(row) && (only.isEmpty || only.contains(row['translationId'])))
        row,
  ];
  // Windows may still hold a database that has just been read, so they are
  // deleted together at the end.
  final work = Directory.systemTemp.createTempSync('world');
  Directory(_output).createSync(recursive: true);
  final report = <String, Map<String, Object?>>{};
  var next = 0;
  Future<void> convert() async {
    while (next < rows.length) {
      final id = rows[next++]['translationId']!;
      report[id] = await Isolate.run(() => check(id, work.path));
    }
  }

  // A few at a time, to leave the computer usable.
  await Future.wait([for (var i = 0; i < 4; i++) convert()]);
  try {
    work.deleteSync(recursive: true);
  } on FileSystemException {
    stdout.writeln('Could not delete ${work.path}');
  }
  File('$_folder/report.json')
      .writeAsStringSync(const JsonEncoder.withIndent(' ').convert(report));
  final good = [
    for (final row in rows)
      if (report[row['translationId']]!['problems'] == 0) row,
  ]..sort((a, b) => _sortKey(a).compareTo(_sortKey(b)));
  stdout.writeln('${good.length} of ${rows.length} match');
  if (only.isNotEmpty) return;
  File(_catalogue).writeAsStringSync(
    '{"version":1,"translations":[\n${[for (final row in good) jsonEncode(_entry(row, report[row['translationId']]!))].join(',\n')}\n]}\n',
  );
}

String _sortKey(Map<String, String> row) =>
    '${row['languageNameInEnglish']!.toLowerCase()} ${row['title']}';

/// Some names hold invisible marks for the direction of writing, which the app
/// works out itself.
String _plain(String name) => name.replaceAll(
  RegExp('[\\u061c\\u200e\\u200f\\u202a-\\u202e\\u2066-\\u2069]'),
  '',
);

Map<String, Object?> _entry(
  Map<String, String> row,
  Map<String, Object?> result,
) {
  final id = row['translationId']!;
  final licence = row['license']!;
  final code = row['languageCode']!;
  return {
    'id': id,
    'abbreviation': id.toUpperCase(),
    'name': _plain(row['title']!),
    'language': row['languageNameInEnglish'],
    'native': _plain(row['languageName']!),
    'locale': _shortCodes[code] ?? code,
    if (row['textDirection'] == 'rtl') 'rtl': true,
    'books': result['books'],
    'licence': licence == 'Public Domain'
        ? 'Public domain.'
        : '${_plain(row['Copyright']!)}. '
              '${licence.replaceFirst('Creative Commons ', 'CC ')}.',
    'details_url': 'https://ebible.org/Scriptures/details.php?id=$id',
    'bytes': result['bytes'],
    'sha256': result['sha256'],
  };
}

/// Two-letter codes, which is how devices name the larger languages.
const _shortCodes = {
  'afr': 'af', 'amh': 'am', 'arb': 'ar', 'asm': 'as', 'ben': 'bn', //
  'ces': 'cs', 'ckb': 'ckb', 'cmn': 'zh', 'dan': 'da', 'deu': 'de', //
  'ekk': 'et', 'ell': 'el', 'eng': 'en', 'ewe': 'ee', 'fin': 'fi', //
  'fra': 'fr', 'gaz': 'om', 'grc': 'el', 'guj': 'gu', 'hau': 'ha', //
  'heb': 'he', 'hbo': 'he', 'hin': 'hi', 'hrv': 'hr', 'hun': 'hu', //
  'ibo': 'ig', 'ind': 'id', 'ita': 'it', 'jpn': 'ja', 'kan': 'kn', //
  'kik': 'ki', 'kor': 'ko', 'lin': 'ln', 'lit': 'lt', 'lug': 'lg', //
  'mal': 'ml', 'mar': 'mr', 'mya': 'my', 'nde': 'nd', 'nld': 'nl', //
  'nob': 'nb', 'npi': 'ne', 'nya': 'ny', 'ory': 'or', 'pan': 'pa', //
  'pes': 'fa', 'pol': 'pl', 'por': 'pt', 'ron': 'ro', 'rus': 'ru', //
  'slk': 'sk', 'sna': 'sn', 'spa': 'es', 'srp': 'sr', 'swe': 'sv', //
  'swh': 'sw', 'tam': 'ta', 'tel': 'te', 'tgl': 'fil', 'tha': 'th', //
  'tur': 'tr', 'twi': 'ak', 'ukr': 'uk', 'urd': 'ur', 'vie': 'vi', //
  'yor': 'yo', 'zul': 'zu',
};

Map<String, Object?> check(String id, String work) {
  try {
    final books = <String, ParsedBook>{};
    final usfm = File('$_folder/${id}_usfm.zip').readAsBytesSync();
    for (final file in ZipDecoder().decodeBytes(usfm)) {
      if (!file.name.endsWith('.usfm')) continue;
      final text = utf8.decode(file.content);
      final code = RegExp(r'\\id\s+(\w{3})').firstMatch(text)?[1];
      final plain = _plainCodes[code?.toUpperCase()];
      if (plain == null) continue;
      final book = parseUsfm(text);
      if (book.verses.isNotEmpty) books[plain] = book;
    }

    final expected = <(String, int), StringBuffer>{};
    final vpl = ZipDecoder().decodeBytes(
      File('$_folder/${id}_vpl.zip').readAsBytesSync(),
    );
    final lines = utf8.decode(
      vpl.firstWhere((file) => file.name.endsWith('_vpl.txt')).content,
    );
    final pattern = RegExp(r'^(\w{3}) (\d+):\S+ (.*)$');
    for (final line in const LineSplitter().convert(lines)) {
      final match = pattern.firstMatch(line.replaceFirst('\uFEFF', '').trim());
      if (match == null || !books.containsKey(match[1])) continue;
      expected
          .putIfAbsent((match[1]!, int.parse(match[2]!)), StringBuffer.new)
          .write(_loose(match[3]!));
    }

    final problems = <String>[];
    var verses = 0;
    var letters = 0;
    var extra = 0;
    for (final MapEntry(key: code, value: book) in books.entries) {
      verses += book.verses.length;
      letters += book.verses.fold(0, (n, verse) => n + verse.text.length);
      final chapters = Book.fromCode(book.code)!.chapterCount;
      if (book.chapterCount > chapters) {
        problems.add('$code has ${book.chapterCount} chapters');
      }
      if (book.verses.any((verse) => _private.hasMatch(verse.text))) {
        problems.add('$code has letters that no font knows');
      }
      // Where the plain text puts a heading differs, so any of them will do.
      final besides = _loose(
        [
          for (final heading in book.headings) heading.text,
          ...book.leftOut,
        ].join('\n'),
      );
      for (var chapter = 1; chapter <= book.chapterCount; chapter++) {
        final plain = '${expected[(code, chapter)] ?? ''}';
        final problem = _compare(
          book,
          chapter,
          plain,
          besides,
          (letters) => extra += letters,
        );
        if (problem != null) problems.add('$code $chapter: $problem');
      }
    }
    // More than a few lines that cannot be compared is not a check.
    if (extra > letters * 0.05) problems.add('$extra letters not compared');
    if (books.isEmpty) problems.add('No books');
    final packed = File('$_output/$id.sqlite.gz');
    if (packed.existsSync()) packed.deleteSync();
    if (problems.isEmpty) {
      final file = File('$work/$id.sqlite');
      writeDatabase(file, [
        for (final book in Book.values) ?books[_plainCodes[book.code]],
      ], world: true);
      packed.writeAsBytesSync(
        GZipCodec(level: 9).encode(file.readAsBytesSync()),
      );
    }
    return {
      if (problems.isEmpty) ...{
        'bytes': packed.lengthSync(),
        'sha256': '${sha256.convert(packed.readAsBytesSync())}',
      },
      'extra': extra,
      'books': books.length,
      'verses': verses,
      'problems': problems.length,
      if (problems.isNotEmpty) 'first': problems.take(3).toList(),
    };
  } on Object catch (error) {
    return {'problems': -1, 'error': '$error'.split('\n').first};
  }
}

/// Every line has to be in [plain], in order. What is left between them must be
/// a heading or a note on the passage. [plain] itself lacks some kinds of
/// lines; their letters are added to [extra]. Null when all is well.
String? _compare(
  ParsedBook book,
  int chapter,
  String plain,
  String besides,
  void Function(int letters) extra,
) {
  var from = 0;
  bool spare(String text) =>
      text.isEmpty || besides.contains(text) || _allSpare(text, besides);
  for (final verse in book.verses.where((v) => v.chapter == chapter)) {
    final cuts = {
      0,
      for (final (offset, _) in verse.lines) offset,
      for (final heading in book.headings)
        if (heading.chapter == chapter && heading.verse == verse.verse)
          heading.offset,
      verse.text.length,
    }.toList()..sort();
    for (var i = 1; i < cuts.length; i++) {
      final part = _loose(verse.text.substring(cuts[i - 1], cuts[i]));
      final at = plain.indexOf(part, from);
      // Text of ours that it does not have, unless it got lost further on.
      if (at < 0 || !spare(plain.substring(from, at))) {
        extra(part.length);
        continue;
      }
      from = at + part.length;
    }
  }
  final rest = plain.substring(from);
  return spare(rest)
      ? null
      : 'lost "${rest.substring(0, rest.length.clamp(0, 60))}"';
}

/// Whether [text] is several headings one after the other.
bool _allSpare(String text, String besides) {
  final all = besides.split('\n').where((part) => part.isNotEmpty).toSet();
  var left = text;
  while (left.isNotEmpty) {
    final next = all
        .where(left.startsWith)
        .fold('', (a, b) => a.length > b.length ? a : b);
    if (next.isEmpty) return false;
    left = left.substring(next.length);
  }
  return true;
}

String _loose(String text) =>
    text.replaceAll(RegExp(r'[\[\] \t\u00A0\r]|\s(?<!\n)'), '');

/// Letters for private use, which look different or empty on every device.
final _private = RegExp('[\uE000-\uF8FF\uFFFD]');

/// USFM book codes, with the ones the plain text uses instead.
final _plainCodes = {
  for (final code
      in ('GEN EXO LEV NUM DEU JOS JDG RUT 1SA 2SA 1KI 2KI 1CH 2CH EZR NEH '
              'EST JOB PSA PRO ECC ISA JER LAM DAN HOS AMO OBA JON MIC HAB '
              'ZEP HAG ZEC MAL MAT LUK ACT ROM 1CO 2CO GAL EPH COL 1TH 2TH '
              '1TI 2TI TIT PHM HEB 1PE 2PE JUD REV')
          .split(' '))
    code: code,
  'SNG': 'SOL', 'EZK': 'EZE', 'JOL': 'JOE', 'NAM': 'NAH', 'MRK': 'MAR', //
  'JHN': 'JOH', 'PHP': 'PHI', 'JAS': 'JAM', '1JN': '1JO', '2JN': '2JO', //
  '3JN': '3JO',
};
