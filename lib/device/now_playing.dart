import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// What the player of the system shows.
@immutable
class Playing {
  const Playing({
    required this.title,
    required this.subtitle,
    required this.length,
    required this.position,
    required this.playing,
    this.waiting = false,
  });

  final String title;
  final String subtitle;
  final Duration length;
  final Duration position;
  final bool playing;

  /// Whether nothing is heard yet, so that the bar has to stand still.
  final bool waiting;
}

/// What is tapped there, or on headphones.
sealed class PlayerOrder {
  const PlayerOrder();
}

class PlayOrder extends PlayerOrder {
  const PlayOrder();
}

class PauseOrder extends PlayerOrder {
  const PauseOrder();
}

class StepOrder extends PlayerOrder {
  const StepOrder(this.by);

  final int by;
}

class SeekOrder extends PlayerOrder {
  const SeekOrder(this.position);

  final Duration position;
}

/// The player that the system shows among the notifications and on the lock
/// screen. While it plays, the system lets the app go on in the background.
abstract interface class NowPlaying {
  Stream<PlayerOrder> get orders;

  /// Null takes the player away.
  Future<void> show(Playing? playing);
}

/// Phones, tablets and the Mac have such a player.
class DeviceNowPlaying implements NowPlaying {
  final _orders = StreamController<PlayerOrder>.broadcast();
  Future<_Handler>? _handler;
  AudioSession? _session;
  bool _active = false;

  /// Whether a call or another app made it pause, which goes by.
  bool _interrupted = false;

  static final _works =
      Platform.isAndroid || Platform.isIOS || Platform.isMacOS;

  /// Only these share their sound among apps by rules.
  static final _shares = Platform.isAndroid || Platform.isIOS;

  @override
  Stream<PlayerOrder> get orders => _orders.stream;

  @override
  Future<void> show(Playing? playing) async {
    if (!_works || (playing == null && _handler == null)) return;
    final _Handler handler;
    try {
      handler = await (_handler ??= _open());
    } on Object {
      // Reading aloud works without it as long as the app is in front.
      return;
    }
    handler.show(playing);
    await _setActive(playing?.playing ?? false);
  }

  Future<_Handler> _open() async {
    if (_shares) {
      final session = _session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.speech());
      session.interruptionEventStream.listen((event) {
        if (event.begin) {
          if (!_active) return;
          _interrupted =
              event.type != AudioInterruptionType.unknown || Platform.isIOS;
          _orders.add(const PauseOrder());
        } else if (_interrupted) {
          _interrupted = false;
          if (event.type == AudioInterruptionType.pause) {
            _orders.add(const PlayOrder());
          }
        }
      });
      // Headphones were pulled out.
      session.becomingNoisyEventStream.listen(
        (_) => _orders.add(const PauseOrder()),
      );
    }
    final picture = await _picture();
    return AudioService.init(
      builder: () => _Handler(_orders.add, picture),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'app.waves.bible.listen',
        androidNotificationChannelName: 'Listening',
        androidNotificationIcon: 'drawable/ic_notification',
      ),
    );
  }

  /// Other apps fall silent, and may go on afterwards.
  Future<void> _setActive(bool active) async {
    // It is told when the interruption ends only while it still takes part.
    if (_interrupted ? !active : active == _active) return;
    _interrupted = false;
    _active = active;
    try {
      await _session?.setActive(active);
    } on PlatformException {
      // Then both are heard.
    }
  }

  /// The system wants the picture as a file.
  static Future<Uri> _picture() async {
    final folder = await getTemporaryDirectory();
    await folder.create(recursive: true);
    final file = File(p.join(folder.path, 'listen-stars.jpg'));
    final bytes = await rootBundle.load('assets/photos/stars.jpg');
    await file.writeAsBytes(Uint8List.sublistView(bytes));
    return file.uri;
  }
}

class _Handler extends BaseAudioHandler {
  _Handler(this._order, this._picture);

  final ValueChanged<PlayerOrder> _order;
  final Uri _picture;

  void show(Playing? now) {
    if (now == null) {
      playbackState.add(PlaybackState());
      return;
    }
    final item = MediaItem(
      id: now.title,
      title: now.title,
      artist: now.subtitle,
      duration: now.length,
      artUri: _picture,
    );
    final last = mediaItem.value;
    if (last?.title != item.title ||
        last?.artist != item.artist ||
        last?.duration != item.duration) {
      mediaItem.add(item);
    }
    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          now.playing ? MediaControl.pause : MediaControl.play,
          MediaControl.skipToNext,
        ],
        systemActions: const {MediaAction.seek},
        androidCompactActionIndices: const [0, 1, 2],
        processingState: now.waiting
            ? AudioProcessingState.buffering
            : AudioProcessingState.ready,
        playing: now.playing,
        updatePosition: now.position,
      ),
    );
  }

  @override
  Future<void> play() async => _order(const PlayOrder());

  @override
  Future<void> pause() async => _order(const PauseOrder());

  @override
  Future<void> stop() async {
    _order(const PauseOrder());
    show(null);
  }

  @override
  Future<void> skipToNext() async => _order(const StepOrder(1));

  @override
  Future<void> skipToPrevious() async => _order(const StepOrder(-1));

  @override
  Future<void> seek(Duration position) async => _order(SeekOrder(position));

  /// Whoever swipes the app away wants it to end.
  @override
  Future<void> onTaskRemoved() => stop();
}

final nowPlayingProvider = Provider<NowPlaying>((ref) => DeviceNowPlaying());
