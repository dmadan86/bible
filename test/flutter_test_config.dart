import 'dart:async';
import 'dart:io';

import 'package:bible_app/theme/app_type.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Lays text out with the app's own fonts, so that tests measure what readers
/// see and not the square test font.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final (family, path) in [
    (AppType.serifFamily, 'assets/fonts/literata/Literata.ttf'),
    (AppType.sansFamily, 'assets/fonts/ibm_plex_sans/IBMPlexSans.ttf'),
  ]) {
    final bytes = File(path).readAsBytesSync();
    final loader = FontLoader(family)
      ..addFont(Future.value(ByteData.sublistView(bytes)));
    await loader.load();
  }
  await testMain();
}
