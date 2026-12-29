import 'dart:io';

import 'src/world.dart';

const _folder = 'build/sources/world';

/// Downloads every free translation of eBible.org, twice: as USFM, and as the
/// plain text it is checked with. Files that are there already are kept.
///
/// Run from the project root: `dart run tool/download_world.dart`
Future<void> main() async {
  Directory(_folder).createSync(recursive: true);
  final client = HttpClient();
  Future<void> get(Uri url) async {
    final file = File('$_folder/${url.pathSegments.last}');
    if (file.existsSync()) return;
    final response = await (await client.getUrl(url)).close();
    if (response.statusCode == HttpStatus.notFound) {
      // Listed, but not there. The build leaves it out.
      await response.drain<void>();
      stdout.writeln('Not found: $url');
      return;
    }
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('HTTP ${response.statusCode}', uri: url);
    }
    final partial = File('${file.path}.partial');
    await response.pipe(partial.openWrite());
    await partial.rename(file.path);
  }

  try {
    await get(worldListUrl);
    final urls = [
      for (final row in readCatalogue(File('$_folder/translations.csv')))
        if (isFree(row))
          for (final kind in ['usfm', 'vpl'])
            worldListUrl.resolve('${row['translationId']}_$kind.zip'),
    ];
    var next = 0;
    // Few at a time, as the site is run by volunteers.
    await Future.wait([
      for (var i = 0; i < 4; i++)
        () async {
          while (next < urls.length) {
            await get(urls[next++]);
          }
        }(),
    ]);
    stdout.writeln('${urls.length} files');
  } finally {
    client.close();
  }
}
