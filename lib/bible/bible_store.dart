import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../links/link_database.dart';
import 'bible_database.dart';

class Translation {
  const Translation({
    required this.id,
    required this.abbreviation,
    required this.name,
    required this.sha256,
  });

  factory Translation.fromJson(Map<String, Object?> json) => Translation(
    id: json['id']! as String,
    abbreviation: json['abbreviation']! as String,
    name: json['name']! as String,
    sha256: json['sha256']! as String,
  );

  final String id;
  final String abbreviation;
  final String name;
  final String sha256;

  static List<Translation> listFromManifest(String manifest) => [
    for (final json
        in (jsonDecode(manifest) as Map<String, Object?>)['translations']!
            as List<Object?>)
      Translation.fromJson(json! as Map<String, Object?>),
  ];
}

abstract interface class BibleStore {
  Future<List<Translation>> translations();
  Future<BibleDatabase> open(Translation translation);
  Future<LinkDatabase> openLinks();
}

/// Translations and verse links shipped inside the app.
///
/// SQLite needs a real file, so each database is copied out of the app bundle the
/// first time it is opened. The copy belongs in a cache directory: it can be
/// made again at any time and should not fill up the user's backups.
class BundledBibleStore implements BibleStore {
  BundledBibleStore({required this.directory, AssetBundle? bundle})
    : _bundle = bundle ?? rootBundle;

  final Future<Directory> Function() directory;
  final AssetBundle _bundle;

  @override
  Future<List<Translation>> translations() async =>
      Translation.listFromManifest(
        await _bundle.loadString('assets/bible/manifest.json'),
      );

  @override
  Future<BibleDatabase> open(Translation translation) async =>
      BibleDatabase.open(
        await _unpack(
          'assets/bible/${translation.id}.sqlite',
          id: translation.id,
          sha256: translation.sha256,
        ),
      );

  @override
  Future<LinkDatabase> openLinks() async {
    final manifest = jsonDecode(
      await _bundle.loadString('assets/links/manifest.json'),
    ) as Map<String, Object?>;
    return LinkDatabase.open(
      await _unpack(
        'assets/links/links.sqlite',
        id: 'links',
        sha256: manifest['sha256']! as String,
      ),
    );
  }

  /// Path of an up-to-date copy of a bundled database.
  Future<String> _unpack(
    String asset, {
    required String id,
    required String sha256,
  }) async {
    final folder = Directory(p.join((await directory()).path, 'bible'));
    final name = '$id-${sha256.substring(0, 12)}';
    final file = File(p.join(folder.path, '$name.sqlite'));
    if (!file.existsSync()) {
      await folder.create(recursive: true);
      await _deleteOldCopies(folder, id);
      final data = await _bundle.load(asset);
      // Renamed only when complete, so a crash cannot leave half a file.
      final partial = File('${file.path}.partial');
      await partial.writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        flush: true,
      );
      await partial.rename(file.path);
    }
    return file.path;
  }

  Future<void> _deleteOldCopies(Directory folder, String id) async {
    await for (final entry in folder.list()) {
      if (p.basename(entry.path).startsWith('$id-')) {
        await entry.delete();
      }
    }
  }
}
