import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';

/// Saves [url] as the file [path] and tells how many bytes have come in. Fails
/// unless it is exactly the file with this size and checksum.
Stream<int> downloadFile(
  HttpClient client, {
  required Uri url,
  required String path,
  required int bytes,
  required String sha256Hex,
}) async* {
  final request = await client.getUrl(url);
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
      if (received > bytes) throw const FormatException('Too long');
      await out.writeFrom(chunk);
      hash.add(chunk);
      if (received - told > 200000) yield told = received;
    }
  } finally {
    await out.close();
  }
  hash.close();
  if ('${digest.value}' != sha256Hex) {
    throw const FormatException('Not the file that was expected');
  }
  yield received;
}

class _Digest implements Sink<Digest> {
  late final Digest value;

  @override
  void add(Digest data) => value = data;

  @override
  void close() {}
}
