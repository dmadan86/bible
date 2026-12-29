import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:flutter/foundation.dart';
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

  /// Files of the pieces that were ordered. Null when one was dropped.
  final _made = <String, Future<String?>>{};

  /// What has yet to be made. Pieces are made one at a time.
  final _orders = Queue<({String piece, Completer<String?> done})>();
  bool _making = false;

  @override
  Future<bool> start(double speed) async {
    _setSpeed(speed);
    await _loaded();
    await keepScreenOn(enable: true);
    return true;
  }

  void _setSpeed(double speed) {
    if (speed == _speed) return;
    _drop();
    _forget();
    _speed = speed;
  }

  Future<VoiceEngine> _loaded() async {
    try {
      return await (_engine ??= load());
    } on Object {
      // Tried again next time.
      _engine = null;
      rethrow;
    }
  }

  Iterable<String> _pieces(String text) =>
      piecesOf(text, usesWordList: choice.pack.usesWordList);

  Future<String?> _make(String piece) {
    if (_made[piece] case final made?) return made;
    final done = Completer<String?>();
    _orders.add((piece: piece, done: done));
    _work();
    return _made[piece] = done.future;
  }

  Future<void> _work() async {
    if (_making) return;
    _making = true;
    while (_orders.isNotEmpty) {
      final (:piece, :done) = _orders.removeFirst();
      try {
        final speed = _speed;
        final path = p.join((await workFolder()).path, 'piece-${_files++}.wav');
        final engine = await _loaded();
        if (_closed) {
          done.complete(null);
          continue;
        }
        await engine.make(
          piece,
          number: choice.voice.number,
          speed: speed,
          path: path,
        );
        done.complete(path);
      } on Object catch (error, trace) {
        if (identical(_made[piece], done.future)) _made.remove(piece)?.ignore();
        done.completeError(error, trace);
      }
    }
    _making = false;
  }

  /// Nothing waits for what is wanted no longer.
  void _drop() {
    for (final (:piece, :done) in _orders) {
      _made.remove(piece)?.ignore();
      done.complete(null);
    }
    _orders.clear();
  }

  @override
  void prepare(String text, {double? speed}) {
    if (speed != null) {
      _drop();
      _setSpeed(speed);
    }
    for (final piece in _pieces(text)) {
      // Whoever plays it hears of a problem.
      _make(piece).ignore();
    }
  }

  @override
  Future<void> speak(String text, {ValueChanged<double>? onPart}) async {
    final run = _run;
    final pieces = _pieces(text).toList();
    for (final piece in pieces) {
      _make(piece).ignore();
    }
    final all = pieces.fold(0, (sum, piece) => sum + piece.length);
    var before = 0;
    for (final piece in pieces) {
      final path = await _make(piece);
      if (path == null || run != _run) return;
      final length = onPart == null ? null : await _lengthOf(path);
      if (run != _run) return;
      final watch = Stopwatch();
      final said = before;
      // The model does not tell when it says which word, so the words are
      // spread evenly over the sound.
      final ticks = length == null || length == Duration.zero
          ? null
          : Timer.periodic(const Duration(milliseconds: 80), (_) {
              final part = watch.elapsedMicroseconds / length.inMicroseconds;
              onPart!((said + piece.length * part.clamp(0, 1)) / all);
            });
      try {
        await player.playFile(
          path,
          onStart: () {
            if (run != _run) return;
            watch.start();
            onPart?.call(said / all);
          },
        );
      } finally {
        ticks?.cancel();
      }
      before += piece.length;
      if (run != _run) return;
      unawaited(_made.remove(piece));
      File(path).delete().ignore();
    }
  }

  /// How long a sound of the engine takes, from the start of its file: bytes a
  /// second at 28, and bytes of sound at 40. Null for anything else.
  static Future<Duration?> _lengthOf(String path) async {
    final file = await File(path).open();
    try {
      final head = await file.read(44);
      if (head.length < 44 || String.fromCharCodes(head, 0, 4) != 'RIFF') {
        return null;
      }
      final data = ByteData.sublistView(head);
      final rate = data.getUint32(28, Endian.little);
      if (rate == 0) return null;
      final bytes = data.getUint32(40, Endian.little);
      return Duration(microseconds: bytes * 1000000 ~/ rate);
    } finally {
      await file.close();
    }
  }

  @override
  Future<void> stop() async {
    _run++;
    _drop();
    await player.stop();
    await keepScreenOn(enable: false);
  }

  void _forget() {
    for (final path in _made.values) {
      path.then((path) async {
        if (path != null) await File(path).delete();
      }).ignore();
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
