import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

import '../../device/download.dart';
import '../translation.dart';

/// The downloaded translations on this device.
abstract interface class TranslationFiles {
  /// Ids of the translations that are here.
  Future<Set<String>> installed();

  Future<String> pathOf(Translation translation);

  /// Downloads [translation], and tells how much of it is there, from 0 to 1.
  /// It is complete and checked when the stream ends. Stops when the listener
  /// does.
  Stream<double> download(Translation translation);

  Future<void> delete(Translation translation);
}

class DiskTranslationFiles implements TranslationFiles {
  DiskTranslationFiles({this.folder, Uri? source})
    : _source = source ?? Uri.parse(_address);

  /// Where the packed files are, with a slash at the end.
  static const _address = String.fromEnvironment('TRANSLATIONS_URL');

  /// False while the app was built without an address to download from.
  static const available = _address != '';

  /// Null for the usual place.
  final Directory? folder;
  final Uri _source;
  static const _unfinished = '.part-';

  /// They can be downloaded again, so they stay out of backups, as the voices
  /// do.
  late final Future<Directory> _root = () async {
    if (folder case final folder?) return folder;
    final parent = Platform.isIOS || Platform.isMacOS
        ? await getApplicationCacheDirectory()
        : await getApplicationSupportDirectory();
    return Directory(p.join(parent.path, 'translations'));
  }();

  @override
  Future<String> pathOf(Translation translation) async =>
      p.join((await _root).path, '${translation.id}.sqlite');

  @override
  Future<Set<String>> installed() async {
    final root = await _root;
    if (!await root.exists()) return {};
    final ids = <String>{};
    await for (final entry in root.list()) {
      // Left behind when the app was closed during a download.
      if (entry.path.contains(_unfinished)) {
        await entry.delete();
      } else if (p.extension(entry.path) == '.sqlite') {
        // A file only gets this name once it was checked.
        ids.add(p.basenameWithoutExtension(entry.path));
      }
    }
    return ids;
  }

  @override
  Future<void> delete(Translation translation) async {
    final file = File(await pathOf(translation));
    if (await file.exists()) await file.delete();
  }

  @override
  Stream<double> download(Translation translation) async* {
    final TranslationDownload(:bytes, :sha256) = translation.download!;
    final path = await pathOf(translation);
    await Directory(p.dirname(path)).create(recursive: true);
    // A name of its own, as one that was cancelled may still be clearing up.
    final time = DateTime.now().microsecondsSinceEpoch;
    final packed = File('$path$_unfinished$time.gz');
    final unpacked = File('$path$_unfinished$time');
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    try {
      await for (final received in downloadFile(
        client,
        url: _source.resolve('${translation.id}.sqlite.gz'),
        path: packed.path,
        bytes: bytes,
        sha256Hex: sha256,
      )) {
        yield received / bytes;
      }
      await _unpack(packed.path, unpacked.path);
      await unpacked.rename(path);
    } finally {
      client.close(force: true);
      for (final file in [packed, unpacked]) {
        if (await file.exists()) await file.delete();
      }
    }
  }

  /// Unpacks the file, and makes the index for the search, which would double
  /// the download.
  static Future<void> _unpack(String from, String to) => Isolate.run(() {
    File(to).writeAsBytesSync(gzip.decode(File(from).readAsBytesSync()));
    final db = sqlite3.open(to);
    try {
      // Vowel signs belong to the word in the scripts of India.
      db.execute('''
        PRAGMA journal_mode = OFF;
        CREATE VIRTUAL TABLE verses_fts USING fts5 (
          text, content = 'verses', content_rowid = 'id',
          tokenize = "unicode61 categories 'L* N* Co Mn Mc'"
        );
        INSERT INTO verses_fts (verses_fts) VALUES ('rebuild');
      ''');
    } finally {
      db.close();
    }
  });
}

final translationFilesProvider = Provider<TranslationFiles>(
  (ref) => DiskTranslationFiles(),
);

/// Whether other languages can be offered.
final languagesAvailableProvider = Provider<bool>(
  (ref) => DiskTranslationFiles.available,
);
