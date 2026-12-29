import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What is tapped in the window. [close] is the button of the system.
enum MiniButton { previous, toggle, next, close }

/// The small window over other apps in which reading aloud goes on when the
/// app is left.
abstract interface class MiniPlayer {
  /// Whether the app is in that window.
  Stream<bool> get small;

  /// Buttons of the window that are tapped.
  Stream<MiniButton> get taps;

  /// The window opens only when the app is left while it is [playing].
  Future<void> setPlaying({required bool playing});
}

/// Only Android has such a window for more than films.
class DeviceMiniPlayer implements MiniPlayer {
  DeviceMiniPlayer() {
    if (!Platform.isAndroid) return;
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'small':
          _small.add(call.arguments as bool);
        case 'tapped':
          _taps.add(MiniButton.values.byName(call.arguments as String));
        case 'closed':
          _taps.add(MiniButton.close);
      }
    });
  }

  static const _channel = MethodChannel('app.waves.bible/mini_player');
  final _small = StreamController<bool>.broadcast();
  final _taps = StreamController<MiniButton>.broadcast();

  @override
  Stream<bool> get small => _small.stream;

  @override
  Stream<MiniButton> get taps => _taps.stream;

  @override
  Future<void> setPlaying({required bool playing}) async {
    if (Platform.isAndroid) await _channel.invokeMethod('playing', playing);
  }
}

final miniPlayerProvider = Provider<MiniPlayer>((ref) => DeviceMiniPlayer());
