import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:path/path.dart' as p;
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import 'silence.dart';
import 'voice_pack.dart';

/// Turns text into sound with a downloaded pack.
abstract interface class VoiceEngine {
  /// Writes [text], spoken by voice [number], to the file [path].
  Future<void> make(
    String text, {
    required int number,
    required double speed,
    required String path,
  });

  Future<void> close();
}

typedef _Order = ({int id, String text, int number, double speed, String path});

/// Works in an isolate of its own, since a sentence can take seconds.
class SherpaEngine implements VoiceEngine {
  SherpaEngine._(this._isolate, this._orders, this._replies) {
    _replies.listen((reply) {
      final (int id, String? error) = reply as (int, String?);
      final waiting = _waiting.remove(id);
      error == null
          ? waiting?.complete()
          : waiting?.completeError(Exception(error));
    });
  }

  /// Loads the pack that was unpacked in [folder]. [words] is the path of the
  /// word list.
  static Future<SherpaEngine> load(
    VoicePack pack, {
    required String folder,
    required String words,
  }) async {
    final port = ReceivePort();
    final replies = port.asBroadcastStream();
    final isolate = await Isolate.spawn(_work, (
      port.sendPort,
      pack.model,
      folder,
      words,
    ));
    final first = await replies.first;
    if (first is! SendPort) {
      port.close();
      throw Exception('$first');
    }
    return SherpaEngine._(isolate, first, replies).._port = port;
  }

  final Isolate _isolate;
  final SendPort _orders;
  final Stream<Object?> _replies;
  late final ReceivePort _port;
  final _waiting = <int, Completer<void>>{};
  int _last = 0;

  @override
  Future<void> make(
    String text, {
    required int number,
    required double speed,
    required String path,
  }) {
    final id = ++_last;
    final done = _waiting[id] = Completer<void>();
    _orders.send((
      id: id,
      text: text,
      number: number,
      speed: speed,
      path: path,
    ));
    return done.future;
  }

  /// Ends after the sentence that is being made, which frees the memory.
  @override
  Future<void> close() async {
    final ended = ReceivePort();
    _isolate.addOnExitListener(ended.sendPort);
    _orders.send(null);
    await ended.first;
    ended.close();
    _port.close();
    for (final waiting in _waiting.values) {
      waiting.completeError(Exception('closed'));
    }
    _waiting.clear();
  }

  static sherpa.OfflineTtsModelConfig _config(
    VoiceModel model,
    String folder,
    String words,
  ) {
    String file(String name) => p.join(folder, name);
    // More does not help on phones, which have few fast cores.
    final threads = Platform.numberOfProcessors >= 6 ? 4 : 2;
    return switch (model) {
      VoiceModel.supertonic => sherpa.OfflineTtsModelConfig(
        supertonic: sherpa.OfflineTtsSupertonicModelConfig(
          durationPredictor: file('duration_predictor.int8.onnx'),
          textEncoder: file('text_encoder.int8.onnx'),
          vectorEstimator: file('vector_estimator.int8.onnx'),
          vocoder: file('vocoder.int8.onnx'),
          ttsJson: file('tts.json'),
          unicodeIndexer: file('unicode_indexer.bin'),
          voiceStyle: file('voice.bin'),
        ),
        numThreads: threads,
        debug: false,
      ),
      VoiceModel.kitten => sherpa.OfflineTtsModelConfig(
        kitten: sherpa.OfflineTtsKittenModelConfig(
          model: file('model.int8.onnx'),
          voices: file('voices.bin'),
          tokens: file('tokens.txt'),
          lexicon: words,
        ),
        numThreads: threads,
        debug: false,
      ),
      VoiceModel.kokoro => sherpa.OfflineTtsModelConfig(
        kokoro: sherpa.OfflineTtsKokoroModelConfig(
          model: file('model.int8.onnx'),
          voices: file('voices.bin'),
          tokens: file('tokens.txt'),
          lexicon: words,
        ),
        numThreads: threads,
        debug: false,
      ),
      VoiceModel.piper => sherpa.OfflineTtsModelConfig(
        vits: sherpa.OfflineTtsVitsModelConfig(
          model: file('model.int8.onnx'),
          tokens: file('tokens.txt'),
          lexicon: words,
        ),
        numThreads: threads,
        debug: false,
      ),
    };
  }

  static void _work((SendPort, VoiceModel, String, String) start) {
    final (replies, model, folder, words) = start;
    final sherpa.OfflineTts tts;
    try {
      sherpa.initBindings();
      tts = sherpa.OfflineTts(
        sherpa.OfflineTtsConfig(model: _config(model, folder, words)),
      );
    } catch (error) {
      replies.send('$error');
      return;
    }
    final orders = ReceivePort();
    replies.send(orders.sendPort);
    orders.listen((order) {
      if (order == null) {
        tts.free();
        orders.close();
        return;
      }
      final (:id, :text, :number, :speed, :path) = order as _Order;
      String? error;
      try {
        final audio = tts.generateWithConfig(
          text: text,
          config: sherpa.OfflineTtsGenerationConfig(
            sid: number,
            speed: speed,
            extra: model == VoiceModel.supertonic
                ? const {'lang': 'en'}
                : const {},
          ),
        );
        final written =
            audio.samples.isNotEmpty &&
            sherpa.writeWave(
              filename: path,
              samples: withoutSilence(audio.samples, audio.sampleRate),
              sampleRate: audio.sampleRate,
            );
        if (!written) error = 'No sound';
      } catch (problem) {
        error = '$problem';
      }
      replies.send((id, error));
    });
  }
}
