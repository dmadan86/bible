import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'voice_pack.dart';

/// The downloaded packs on this device.
abstract interface class VoiceFiles {
  Future<Set<VoicePack>> installed();

  Future<Directory> folderOf(VoicePack pack);

  /// Downloads [pack], and tells how much of it is there, from 0 to 1. The
  /// pack is complete and checked when the stream ends. Stops when the
  /// listener does.
  Stream<double> download(VoicePack pack);

  Future<void> delete(VoicePack pack);
}

class DiskVoiceFiles implements VoiceFiles {
  DiskVoiceFiles([this._folder]);

  final Directory? _folder;
  static const _unfinished = '.part-';

  /// Packs can be downloaded again, so they stay out of backups: Apple asks
  /// for the cache folder, and Android leaves `voices` out by its own rules.
  late final Future<Directory> _root = () async {
    if (_folder != null) return _folder;
    final parent = Platform.isIOS || Platform.isMacOS
        ? await getApplicationCacheDirectory()
        : await getApplicationSupportDirectory();
    return Directory(p.join(parent.path, 'voices'));
  }();

  @override
  Future<Directory> folderOf(VoicePack pack) async =>
      Directory(p.join((await _root).path, pack.id));

  @override
  Future<Set<VoicePack>> installed() async {
    final root = await _root;
    if (!await root.exists()) return {};
    // Left behind when the app was closed during a download.
    await for (final folder in root.list()) {
      if (folder.path.contains(_unfinished)) {
        await folder.delete(recursive: true);
      }
    }
    return {
      for (final pack in VoicePack.all)
        // The folder only gets its name once everything in it was checked.
        if (await (await folderOf(pack)).exists()) pack,
    };
  }

  @override
  Future<void> delete(VoicePack pack) async {
    final folder = await folderOf(pack);
    if (await folder.exists()) await folder.delete(recursive: true);
  }

  @override
  Stream<double> download(VoicePack pack) async* {
    final folder = await folderOf(pack);
    // A name of its own, as one that was cancelled may still be clearing up.
    final time = DateTime.now().microsecondsSinceEpoch;
    final unfinished = Directory('${folder.path}$_unfinished$time');
    await unfinished.create(recursive: true);
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    var finished = false;
    try {
      var before = 0;
      for (final file in pack.files) {
        final path = p.join(unfinished.path, file.name);
        await for (final bytes in _fetch(client, file, path)) {
          yield (before + bytes) / pack.bytes;
        }
        before += file.bytes;
        if (file.isArchive) await unpack(path, unfinished.path);
      }
      if (await folder.exists()) await folder.delete(recursive: true);
      await unfinished.rename(folder.path);
      finished = true;
    } finally {
      client.close(force: true);
      if (!finished && await unfinished.exists()) {
        await unfinished.delete(recursive: true);
      }
    }
  }

  /// Saves [file] and tells how many bytes have come in.
  Stream<int> _fetch(HttpClient client, PackFile file, String path) async* {
    final request = await client.getUrl(Uri.parse(file.url));
    final response = await request.close();
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('${response.statusCode}', uri: request.uri);
    }
    final digest = _Digest();
    final hash = sha256.startChunkedConversion(digest);
    final out = await File(path).open(mode: FileMode.writeOnly);
    var received = 0;
    var told = 0;
    try {
      await for (final chunk in response.timeout(const Duration(seconds: 30))) {
        received += chunk.length;
        if (received > file.bytes) throw const FormatException('Too long');
        await out.writeFrom(chunk);
        hash.add(chunk);
        if (received - told > 200000) yield told = received;
      }
    } finally {
      await out.close();
    }
    hash.close();
    if ('${digest.value}' != file.sha256) {
      throw const FormatException('Not the file that was expected');
    }
    yield received;
  }

  /// Takes the files that the engine needs out of [archive], and deletes it.
  static Future<void> unpack(String archive, String folder) => Isolate.run(() {
    final tar = '$archive.tar';
    final packed = InputFileStream(archive);
    final unpacked = OutputFileStream(tar);
    BZip2Decoder().decodeStream(packed, unpacked);
    unpacked.closeSync();
    packed.closeSync();
    final input = InputFileStream(tar);
    for (final entry in TarDecoder().decodeStream(input)) {
      final name = p.posix.basename(entry.name);
      final needed =
          name.endsWith('.onnx') ||
          name == 'voices.bin' ||
          name == 'tokens.txt';
      if (!entry.isFile || !needed) continue;
      // One name for all packs, whatever the archive calls it.
      final out = OutputFileStream(
        p.join(folder, name.endsWith('.onnx') ? 'model.int8.onnx' : name),
      );
      entry.writeContent(out);
      out.closeSync();
    }
    input.closeSync();
    File(tar).deleteSync();
    File(archive).deleteSync();
  });
}

class _Digest implements Sink<Digest> {
  Digest? value;

  @override
  void add(Digest data) => value = data;

  @override
  void close() {}
}

final voiceFilesProvider = Provider<VoiceFiles>((ref) => DiskVoiceFiles());
