import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

/// The system's share sheet. It points at [from], the button that opened it,
/// on screens where it is a small window.
abstract interface class Sharing {
  Future<void> text(String text, {required Rect from});

  Future<void> image(Uint8List png, {required String name, required Rect from});
}

class DeviceSharing implements Sharing {
  @override
  Future<void> text(String text, {required Rect from}) => SharePlus.instance
      .share(ShareParams(text: text, sharePositionOrigin: from));

  @override
  Future<void> image(
    Uint8List png, {
    required String name,
    required Rect from,
  }) => SharePlus.instance.share(
    ShareParams(
      files: [XFile.fromData(png, mimeType: 'image/png')],
      fileNameOverrides: [name],
      sharePositionOrigin: from,
    ),
  );
}

final sharingProvider = Provider<Sharing>((ref) => DeviceSharing());
