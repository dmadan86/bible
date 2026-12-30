import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:bible_app/content/content_pack.dart';
import 'package:crypto/crypto.dart';

const _output = 'build/content';
const _content = 'assets/content';

/// Packs the verses, shelves, threads and notices in [_content], ready to be put
/// online, so that readers get them without a new release of the app.
///
///     dart run tool/publish_content.dart <key file>
///
/// The key file holds the secret half of [ContentPack.publicKey] and is never
/// part of the project. `--new-key` before it makes one. The version in
/// `online.json` is raised, and the tests of the content have to pass.
///
/// Then upload `build/content` to the folder that CONTENT_URL names: the photos
/// first, and content.pack last. A photo that changes needs a new name.
Future<void> main(List<String> arguments) async {
  final makesKey = arguments.contains('--new-key');
  final path = arguments.where((a) => !a.startsWith('--')).singleOrNull;
  if (path == null) {
    stderr.writeln('Name the key file.');
    exit(64);
  }
  final file = File(path);
  if (makesKey) {
    if (file.existsSync()) {
      stderr.writeln('$path is there already.');
      exit(73);
    }
    final random = Random.secure();
    final secret = [for (var i = 0; i < 32; i++) random.nextInt(256)];
    file.writeAsStringSync(base64Encode(secret));
    stdout.writeln('Public key: ${await ContentPack.publicKeyOf(secret)}');
    return;
  }
  final secret = base64Decode(file.readAsStringSync().trim());
  if (await ContentPack.publicKeyOf(secret) != ContentPack.publicKey) {
    stderr.writeln('The app does not know this key.');
    exit(65);
  }

  final list = File('$_content/online.json');
  final before = list.readAsStringSync();
  final version = (jsonDecode(before) as Map<String, Object?>)['version']!;
  final raised = (version as int) + 1;
  list.writeAsStringSync(
    before.replaceFirst('"version": $version', '"version": $raised'),
  );
  final test = await Process.start(
    'flutter',
    [
      'test',
      'test/content_test.dart',
      'test/moments_test.dart',
      'test/thread_test.dart',
    ],
    runInShell: true,
    mode: ProcessStartMode.inheritStdio,
  );
  if (await test.exitCode != 0) {
    list.writeAsStringSync(before);
    stderr.writeln('Not packed.');
    exit(1);
  }

  final folder = Directory(_output);
  if (folder.existsSync()) folder.deleteSync(recursive: true);
  final photos = Directory('$_output/photos')..createSync(recursive: true);
  final content = readContent();
  for (final name in photosIn(content)) {
    final bytes = File('assets/$name.jpg').readAsBytesSync();
    File('${photos.path}/${sha256.convert(bytes)}.jpg').writeAsBytesSync(bytes);
  }
  final pack = await ContentPack.seal(content, secret);
  File('$_output/${ContentPack.name}').writeAsBytesSync(pack);
  stdout.writeln('Version $raised, ${pack.length} bytes, in $_output');
}

/// Everything in [_content] as it goes into a pack.
Map<String, Object?> readContent() {
  Map<String, Object?> read(String name) =>
      jsonDecode(File('$_content/$name.json').readAsStringSync())
          as Map<String, Object?>;
  final content = {
    ...read('online')..remove('note'),
    for (final name in ['moments', 'collections', 'threads'])
      name: read(name)..remove('note'),
  };
  return {
    ...content,
    'photos': {
      for (final name in photosIn(content))
        name: _describe(File('assets/$name.jpg').readAsBytesSync()),
    },
  };
}

Map<String, Object?> _describe(Uint8List photo) => {
  'sha256': '${sha256.convert(photo)}',
  'bytes': photo.length,
};

/// The names of the photos on the covers of the shelves.
Set<String> photosIn(Map<String, Object?> content) => {
  for (final shelf
      in ((content['collections']! as Map<String, Object?>)['collections']!
              as List<Object?>)
          .cast<Map<String, Object?>>())
    for (final item
        in (shelf['items']! as List<Object?>).cast<Map<String, Object?>>())
      ?item['photo'] as String?,
};
