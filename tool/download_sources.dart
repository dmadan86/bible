import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'src/sources.dart';

/// Downloads the Bible texts and verse links, and records where each file came
/// from.
///
/// Run from the project root: `dart run tool/download_sources.dart`
Future<void> main() async {
  await Directory(sourceDirectory).create(recursive: true);
  final client = HttpClient();
  try {
    final records = await Future.wait([
      for (final source in sources)
        for (final url in [source.url, source.plainTextUrl])
          _download(client, url),
      _download(client, linksUrl),
    ]);
    await File('$sourceDirectory/downloads.json').writeAsString(
      const JsonEncoder.withIndent('  ').convert(Map.fromEntries(records)),
    );
  } finally {
    client.close();
  }
}

Future<MapEntry<String, Object>> _download(HttpClient client, Uri url) async {
  final response = await (await client.getUrl(url)).close();
  if (response.statusCode != HttpStatus.ok) {
    throw HttpException('HTTP ${response.statusCode}', uri: url);
  }
  final bytes = await response.expand((chunk) => chunk).toList();
  final name = url.pathSegments.last;
  await File('$sourceDirectory/$name').writeAsBytes(bytes);
  stdout.writeln('$name: ${bytes.length} bytes');
  return MapEntry(name, {
    'url': '$url',
    'downloaded': DateTime.now().toUtc().toIso8601String().substring(0, 10),
    'sha256': '${sha256.convert(bytes)}',
  });
}
