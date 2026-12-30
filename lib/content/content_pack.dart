import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';

/// The content of the app in one file, as it is put online: a signature of 64
/// bytes, then packed JSON. Anyone can read it, but only the holder of the
/// secret key can make one that the app takes.
abstract final class ContentPack {
  static const name = 'content.pack';

  /// The public half of the key of Bible Waves.
  static const publicKey = '9twXi4jJWcxHFHTxSO0epKA3oTbh/+Q0HUlSz/5F+Rk=';

  static const _signature = 64;

  /// Signed along, so that a signature made for anything else is worth nothing
  /// here.
  static final _purpose = utf8.encode('bible-waves-content-1\n');

  static final _ed25519 = DartEd25519();

  static Future<Uint8List> seal(
    Map<String, Object?> content,
    List<int> secret,
  ) async {
    final packed = gzip.encode(utf8.encode(jsonEncode(content)));
    final signature = await _ed25519.sign([
      ..._purpose,
      ...packed,
    ], keyPair: await _ed25519.newKeyPairFromSeed(secret));
    return Uint8List.fromList([...signature.bytes, ...packed]);
  }

  static Future<String> publicKeyOf(List<int> secret) async {
    final pair = await _ed25519.newKeyPairFromSeed(secret);
    return base64Encode((await pair.extractPublicKey()).bytes);
  }

  /// Whether [pack] was made with the secret half of [key].
  static Future<bool> isGenuine(Uint8List pack, String key) async =>
      pack.length > _signature &&
      await _ed25519.verify(
        [..._purpose, ...Uint8List.sublistView(pack, _signature)],
        signature: Signature(
          Uint8List.sublistView(pack, 0, _signature),
          publicKey: SimplePublicKey(
            base64Decode(key),
            type: KeyPairType.ed25519,
          ),
        ),
      );

  /// What is in a [pack] that was found genuine.
  static Map<String, Object?> open(Uint8List pack) => jsonDecode(
    utf8.decode(gzip.decode(Uint8List.sublistView(pack, _signature))),
  ) as Map<String, Object?>;
}
