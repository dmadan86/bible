import 'dart:async';
import 'dart:io';

import 'package:bible_app/bible/bible_database.dart';
import 'package:bible_app/bible/bible_store.dart';
import 'package:bible_app/bible/book.dart';
import 'package:bible_app/bible/reference.dart';
import 'package:bible_app/bible/world/translation_files.dart';
import 'package:bible_app/links/link_database.dart';
import 'package:bible_app/settings/settings.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../tool/build_bible_db.dart';
import '../tool/src/usfm_parser.dart';
import 'support/pump_app.dart';

/// A New Testament of one book, in letters that run from right to left.
final _books = [
  parseUsfm(r'''
\id MAT
\h متى
\c 1
\s1 العنوان
\p
\v 1 في البدء كان
\v 2-3 النور في العالم
\c 2
\p
\v 1 太初有道
'''),
];

Translation _translation(List<int> packed) => Translation.fromCatalogue({
  'id': 'test',
  'abbreviation': 'TEST',
  'name': 'Test Bible',
  'language': 'Arabic',
  'native': 'العربية',
  'locale': 'ar',
  'rtl': true,
  'books': 1,
  'licence': 'Public domain.',
  'details_url': 'https://example.org',
  'bytes': packed.length,
  'sha256': '${sha256.convert(packed)}',
});

/// The bundled translations, and [world] to download.
class _Store implements BibleStore {
  _Store(this.world, this.files);

  final Translation world;
  final TranslationFiles files;
  static const _own = ProjectBibleStore();

  @override
  Future<List<Translation>> translations() => _own.translations();

  @override
  Future<List<Translation>> catalogue() async => [world];

  @override
  Future<BibleDatabase> open(Translation translation) async =>
      translation.id == world.id
      ? BibleDatabase.open(await files.pathOf(translation))
      : _own.open(translation);

  @override
  Future<LinkDatabase> openLinks() => _own.openLinks();
}

/// Files that arrive when the test says so.
class _Files implements TranslationFiles {
  _Files(this.path);

  final String path;
  final present = <String>{};
  late StreamController<double> arriving;

  @override
  Future<Set<String>> installed() async => {...present};

  @override
  Future<String> pathOf(Translation translation) async => path;

  @override
  Stream<double> download(Translation translation) =>
      (arriving = StreamController<double>()).stream;

  @override
  Future<void> delete(Translation translation) async =>
      present.remove(translation.id);
}

void main() {
  late Directory folder;
  late File plain;
  late List<int> packed;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('world_test');
    plain = File(p.join(folder.path, 'plain.db'));
    writeDatabase(plain, _books, world: true);
    packed = gzip.encode(plain.readAsBytesSync());
  });
  // Runs after the app has let go of the file, which Windows insists on.
  tearDown(() async {
    await Future<void>.delayed(Duration.zero);
    try {
      folder.deleteSync(recursive: true);
    } on PathAccessException {
      // Left for the system to clear up.
    }
  });

  group('download', () {
    late HttpServer server;
    late DiskTranslationFiles files;
    var answer = <int>[];

    setUp(() async {
      // The test framework answers every request itself otherwise.
      HttpOverrides.global = null;
      answer = packed;
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) {
        expect(request.uri.path, '/test.sqlite.gz');
        request.response
          ..add(answer)
          ..close();
      });
      files = DiskTranslationFiles(
        folder: Directory(p.join(folder.path, 'files')),
        source: Uri.parse('http://127.0.0.1:${server.port}/'),
      );
    });
    tearDown(() => server.close(force: true));

    test('unpacks a checked file that can be read and searched', () async {
      final translation = _translation(packed);
      expect(await files.download(translation).last, 1);
      expect(await files.installed(), {'test'});

      final bible = BibleDatabase.open(await files.pathOf(translation));
      addTearDown(bible.close);
      final verses = bible.chapter(Book.matthew, 1).verses;
      expect(verses.map((v) => v.label), ['1', '2–3']);
      expect(bible.bookNames[Book.matthew], 'متى');
      expect(bible.search('النور').total, 1);
      // No spaces between the words to go by.
      final found = bible.search('有道').hits.single;
      expect(found.place, const Reference(Book.matthew, 2, 1));
      expect(found.matches, [(2, 4)]);
      // A verse in the middle of joined ones.
      expect(
        bible.verseText(const Reference(Book.matthew, 1, 3)),
        'النور في العالم',
      );
      expect(bible.verseText(const Reference(Book.matthew, 1, 4)), isNull);
      expect(bible.has(Book.genesis), isFalse);
      expect(
        bible.nearest(const Reference(Book.genesis, 5)),
        const Reference(Book.matthew, 1),
      );
      expect(
        bible.nearest(const Reference(Book.revelation, 5)),
        const Reference(Book.matthew, 2),
      );
    });

    test('keeps nothing of a file that is not the expected one', () async {
      answer = [...packed]..last ^= 1;
      await expectLater(
        files.download(_translation(packed)).drain<void>(),
        throwsFormatException,
      );
      expect(await files.installed(), isEmpty);
      expect(Directory(p.join(folder.path, 'files')).listSync(), isEmpty);
    });

    test('deletes a translation', () async {
      final translation = _translation(packed);
      await files.download(translation).drain<void>();
      await files.delete(translation);
      expect(await files.installed(), isEmpty);
    });
  });

  group('app', () {
    late _Files files;
    late Translation translation;
    late List<Override> overrides;

    setUp(() {
      files = _Files(plain.path);
      translation = _translation(packed);
      overrides = [
        translationFilesProvider.overrideWithValue(files),
        languagesAvailableProvider.overrideWithValue(true),
      ];
    });

    testWidgets('a language is found, downloaded and opened', (tester) async {
      final semantics = tester.ensureSemantics();
      final app = await pumpApp(
        tester,
        store: _Store(translation, files),
        overrides: overrides,
      );
      await tester.tap(find.text('Read').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('KJV').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('More languages'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(EditableText), 'klingon');
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Download Test Bible'), findsNothing);
      await tester.enterText(find.byType(EditableText), 'arab');
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Download Test Bible'));
      await tester.pump();
      files.arriving.add(0.5);
      await tester.pump();
      await tester.pump();
      expect(find.text('Downloading, 50%'), findsOneWidget);
      files.arriving.close().ignore();
      await tester.pumpAndSettle();
      expect(app.read(settingsProvider).translationId, 'test');
      semantics.dispose();
    });

    testWidgets('a book it does not have leads to the nearest one', (
      tester,
    ) async {
      files.present.add('test');
      await pumpApp(
        tester,
        store: _Store(translation, files),
        overrides: overrides,
        preferences: {'translation': 'test'},
      );
      await tester.tap(find.text('Read').last);
      await tester.pumpAndSettle();
      expect(
        find.text('This translation does not have Psalm 23.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Go to Matthew 1'));
      await tester.pumpAndSettle();
      expect(find.text('2–3'), findsOneWidget);
      final text = find.textContaining('في البدء', findRichText: true).first;
      expect(Directionality.of(tester.element(text)), TextDirection.rtl);
    });
  });
}
