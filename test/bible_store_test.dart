import 'dart:io';

import 'package:bible_app/bible/bible_store.dart';
import 'package:bible_app/bible/book.dart';
import 'package:bible_app/bible/reference.dart';
import 'package:bible_app/bible/world/translation_files.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory cache;
  late BundledBibleStore store;

  setUp(() {
    cache = Directory.systemTemp.createTempSync('bible_store_test');
    store = BundledBibleStore(
      directory: () async => cache,
      files: DiskTranslationFiles(folder: cache),
    );
  });
  tearDown(() => cache.deleteSync(recursive: true));

  List<String> files() => [
    for (final file in Directory(p.join(cache.path, 'bible')).listSync())
      p.basename(file.path),
  ];

  test('copies a translation out of the app once and opens it', () async {
    final translation = (await store.translations()).first;
    final first = await store.open(translation);
    expect(first.chapter(Book.genesis, 1).verses, hasLength(31));
    first.close();

    final copy = File(p.join(cache.path, 'bible', files().single));
    final written = copy.lastModifiedSync();
    (await store.open(translation)).close();
    expect(copy.lastModifiedSync(), written);
  });

  test('replaces an outdated or half-written copy', () async {
    final translation = (await store.translations()).first;
    final folder = Directory(p.join(cache.path, 'bible'))..createSync();
    for (final name in ['kjv-000.sqlite', 'kjv-000.sqlite.partial']) {
      File(p.join(folder.path, name)).writeAsStringSync('junk');
    }
    File(p.join(folder.path, 'web-000.sqlite')).writeAsStringSync('other');

    (await store.open(translation)).close();
    expect(files(), hasLength(2));
    expect(files(), contains('web-000.sqlite'));
    expect(files(), isNot(contains('kjv-000.sqlite')));
  });

  test('links open beside the translations', () async {
    (await store.open((await store.translations()).first)).close();
    final links = await store.openLinks();
    expect(links.chaptersFrom(const Reference(Book.psalms, 23)), isNotEmpty);
    links.close();
    expect(files(), hasLength(2));
  });
}
