import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Plays short pieces of sound, one at a time.
abstract interface class ClipPlayer {
  /// Returns when the file has been played, or cut short by [stop]. Calls
  /// [onStart] when it is first heard.
  Future<void> playFile(String path, {VoidCallback? onStart});

  /// The same for an asset, named without `assets/`.
  Future<void> playAsset(String name);

  Future<void> stop();
}

class DeviceClipPlayer implements ClipPlayer {
  late final _player = AudioPlayer()..onPlayerComplete.listen((_) => _finish());

  /// Heard with the iPhone's silent switch on, as other audio is. Android
  /// silences other apps for the whole chapter, not for every piece of it.
  static AudioContext _context({required bool alone}) => AudioContext(
    android: AudioContextAndroid(
      contentType: AndroidContentType.speech,
      audioFocus: alone
          ? AndroidAudioFocus.gainTransient
          : AndroidAudioFocus.none,
    ),
    iOS: AudioContextIOS(),
  );

  Completer<void>? _playing;

  void _finish() {
    final playing = _playing;
    _playing = null;
    playing?.complete();
  }

  Future<void> _play(
    Source source, {
    required bool alone,
    VoidCallback? onStart,
  }) async {
    await stop();
    final playing = _playing = Completer<void>();
    await _player.play(source, ctx: _context(alone: alone));
    if (identical(_playing, playing)) onStart?.call();
    return playing.future;
  }

  @override
  Future<void> playFile(String path, {VoidCallback? onStart}) =>
      _play(DeviceFileSource(path), alone: false, onStart: onStart);

  @override
  Future<void> playAsset(String name) => _play(AssetSource(name), alone: true);

  @override
  Future<void> stop() async {
    if (_playing == null) return;
    await _player.stop();
    _finish();
  }
}

final clipPlayerProvider = Provider<ClipPlayer>((ref) => DeviceClipPlayer());
