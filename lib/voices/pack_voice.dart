import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:wakelock_plus/wakelock_plus.dart';

import '../device/voice.dart';
import 'clip_player.dart';
import 'spoken_text.dart';
import 'voice_engine.dart';
import 'voice_pack.dart';

/// Reads aloud with a downloaded pack. Sound is made ahead of time, because
/// making it can take about as long as playing it.
class PackVoice implements Voice {
  PackVoice({
    required this.choice,
    required this.player,
    required this.load,
    required this.workFolder,
    this.keepScreenOn = WakelockPlus.toggle,
  });

  final VoiceChoice choice;
  final ClipPlayer player;
  final Future<VoiceEngine> Function() load;

  /// Where the sound is kept until it has been played.
  final Future<Directory> Function() workFolder;
  final Future<void> Function({required bool enable}) keepScreenOn;

  Future<VoiceEngine>? _engine;
  double _speed = 1;
  bool _closed = false;

  /// Goes up with every [stop], which ends what was being said.
  int _run = 0;
  int _files = 0;

  /// Pieces that were ordered, in the order they are made.
  final _made = <String, Future<String>>{};

  @override
  Future<bool> start(double speed) async {
    if (speed != _speed) _forget();
    _speed = speed;
    try {
      await (_engine ??= load());
    } on Object {
      // Tried again next time.
      _engine = null;
      rethrow;
    }
    await keepScreenOn(enable: true);
    return true;
  }

  Iterable<String> _pieces(String text) =>
      piecesOf(text, usesWordList: choice.pack.usesWordList);

  Future<String> _make(String piece) => _made[piece] ??= () async {
    final path = p.join((await workFolder()).path, 'piece-${_files++}.wav');
    await (await _engine!).make(
      piece,
      number: choice.voice.number,
      speed: _speed,
      path: path,
    );
    return path;
  }();

  @override
  void prepare(String text) {
    for (final piece in _pieces(text)) {
      // Whoever plays it hears of a problem.
      _make(piece).ignore();
    }
  }

  @override
  Future<void> speak(String text) async {
    final run = _run;
    final pieces = _pieces(text).toList();
    for (final piece in pieces) {
      _make(piece).ignore();
    }
    for (final piece in pieces) {
      final path = await _make(piece);
      if (run != _run) return;
      await player.playFile(path);
      if (run != _run) return;
      unawaited(_made.remove(piece));
      File(path).delete().ignore();
    }
  }

  @override
  Future<void> stop() async {
    _run++;
    await player.stop();
    await keepScreenOn(enable: false);
  }

  void _forget() {
    for (final path in _made.values) {
      path.then((path) => File(path).delete()).ignore();
    }
    _made.clear();
  }

  /// Gives back the memory of the model.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await stop();
    _forget();
    await (await _engine)?.close();
  }
}
