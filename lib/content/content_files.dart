import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../device/download.dart';
import 'content.dart';
import 'content_pack.dart';

/// Newer content than the app came with: where it is online, and where it is
/// kept on this device.
class ContentFiles {
  ContentFiles({
    required this._source,
    this.publicKey = ContentPack.publicKey,
    Directory? folder,
  }) : _given = folder;

  static const _address = String.fromEnvironment('CONTENT_URL');

  /// Null when the app was built without an address, with a slash at the end.
  static ContentFiles? fromBuild() =>
      _address == '' ? null : ContentFiles(source: Uri.parse(_address));

  final Uri _source;
  final String publicKey;
  final Directory? _given;

  static const _most = 2 << 20;
  static const _mostForPhoto = 1 << 20;

  late final Future<Directory> _folder = () async {
    if (_given case final folder?) return folder;
    final support = await getApplicationSupportDirectory();
    return Directory(p.join(support.path, 'content'));
  }();

  Future<File> _file(String name) async =>
      File(p.join((await _folder).path, name));

  Future<String> pathOf(Photo photo) async => (await _file(photo.file)).path;

  /// What was fetched before, or null. It was checked before it was kept.
  Future<Content?> stored() async {
    final file = await _file(ContentPack.name);
    if (!await file.exists()) return null;
    final pack = await file.readAsBytes();
    return Isolate.run(() => Content.fromJson(ContentPack.open(pack)));
  }

  /// Fetches the content that is online now, with its pictures. Null when it is
  /// not newer than [version]. Fails when it is not from Bible Waves or not
  /// complete, and then everything stays as it was.
  Future<Content?> fetch({
    required int version,
    required bool Function(String photo) isInApp,
  }) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    try {
      final tag = await _file('etag');
      final request = await client.getUrl(_source.resolve(ContentPack.name));
      final file = await _file(ContentPack.name);
      if (await tag.exists() && await file.exists()) {
        request.headers.set(
          HttpHeaders.ifNoneMatchHeader,
          await tag.readAsString(),
        );
      }
      final response = await request.close();
      if (response.statusCode == HttpStatus.notModified) return null;
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('${response.statusCode}', uri: request.uri);
      }
      final received = BytesBuilder(copy: false);
      await for (final chunk in response.timeout(const Duration(seconds: 30))) {
        received.add(chunk);
        if (received.length > _most) throw const FormatException('Too long');
      }
      final pack = received.takeBytes();
      final key = publicKey;
      final content = await Isolate.run(() async {
        if (!await ContentPack.isGenuine(pack, key)) {
          throw const FormatException('Not from Bible Waves');
        }
        return Content.fromJson(ContentPack.open(pack));
      });
      // Something old may be genuine too, but must not come back.
      if (content.version <= version) return null;
      await (await _folder).create(recursive: true);
      for (final MapEntry(key: name, value: photo) in content.photos.entries) {
        if (!isInApp(name)) await _fetchPhoto(client, photo);
      }
      await _replace(file, pack);
      if (response.headers.value(HttpHeaders.etagHeader) case final value?) {
        await tag.writeAsString(value);
      } else if (await tag.exists()) {
        await tag.delete();
      }
      return content;
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _fetchPhoto(HttpClient client, Photo photo) async {
    final file = await _file(photo.file);
    if (await file.exists()) return;
    if (photo.bytes > _mostForPhoto) throw const FormatException('Too long');
    final part = File('${file.path}.part');
    await downloadFile(
      client,
      url: _source.resolve('photos/${photo.file}'),
      path: part.path,
      bytes: photo.bytes,
      sha256Hex: photo.sha256,
    ).drain<void>();
    await part.rename(file.path);
  }

  /// In one step, so that a file is never half there.
  static Future<void> _replace(File file, List<int> bytes) async {
    final part = File('${file.path}.part');
    await part.writeAsBytes(bytes, flush: true);
    await part.rename(file.path);
  }

  /// Removes the pictures that [content] does not use.
  Future<void> tidy(Content content) async {
    final folder = await _folder;
    if (!await folder.exists()) return;
    final used = {for (final photo in content.photos.values) photo.file};
    await for (final entry in folder.list()) {
      final name = p.basename(entry.path);
      if (entry is File && name.endsWith('.jpg') && !used.contains(name)) {
        await entry.delete();
      }
    }
  }
}
