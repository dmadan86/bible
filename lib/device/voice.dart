import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// Something that reads aloud.
abstract interface class Voice {
  /// Gets ready to speak at [speed], where 1 is normal, and keeps the screen
  /// on. False when there is no English voice.
  Future<bool> start(double speed);

  /// Returns when [text] has been spoken, or cut short by [stop]. Tells
  /// [onPart] how much of it was, from 0 to 1: always when it begins, and
  /// after that where the voice knows.
  Future<void> speak(String text, {ValueChanged<double>? onPart});

  /// Says that [text] comes next, so that a voice that needs time can begin.
  /// Before [start], [speed] is the one it will be started with.
  void prepare(String text, {double? speed});

  /// Falls silent, and lets the screen go off again.
  Future<void> stop();
}

/// The voice that is built into the device.
class DeviceVoice implements Voice {
  DeviceVoice([this.language = 'en']);

  /// Language code of the text, such as `ta`.
  final String language;

  late final _speech = FlutterTts()
    ..setCompletionHandler(_finish)
    ..setProgressHandler((text, start, end, word) {
      if (_speaking == null || text.isEmpty) return;
      _onPart?.call(end / text.length);
    })
    ..setErrorHandler((message) {
      final speaking = _speaking;
      _speaking = null;
      speaking?.completeError(Exception('$message'));
    });

  Completer<void>? _speaking;
  ValueChanged<double>? _onPart;

  void _finish() {
    final speaking = _speaking;
    _speaking = null;
    speaking?.complete();
  }

  @override
  Future<bool> start(double speed) async {
    final tag = await _language();
    if (tag == null) return false;
    await _speech.setLanguage(tag);
    await _speech.setSpeechRate(rateFor(speed, defaultTargetPlatform));
    // Heard with the iPhone's silent switch on, as other audio is.
    await _speech.setIosAudioCategory(
      IosTextToSpeechAudioCategory.playback,
      const [],
      IosTextToSpeechAudioMode.spokenAudio,
    );
    // The iPhone would fall asleep between two verses.
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      await _speech.autoStopSharedSession(false);
    }
    await WakelockPlus.enable();
    return true;
  }

  /// The language as spoken where the reader lives, if there is a voice for it.
  Future<String?> _language() async {
    final locale = PlatformDispatcher.instance.locale;
    for (final tag in {
      if (locale.languageCode == language) locale.toLanguageTag(),
      if (language == 'en') ...['en-US', 'en-GB'] else language,
    }) {
      if (await _speech.isLanguageAvailable(tag) == true) return tag;
    }
    return null;
  }

  /// Every system counts speed in its own way, with 0.5 as normal in all.
  @visibleForTesting
  static double rateFor(double speed, TargetPlatform platform) =>
      switch (platform) {
        TargetPlatform.iOS || TargetPlatform.macOS => 0.5 + (speed - 1) * 0.15,
        TargetPlatform.windows => speed - 0.5,
        _ => speed * 0.5,
      };

  @override
  Future<void> speak(String text, {ValueChanged<double>? onPart}) async {
    _onPart = onPart;
    final speaking = _speaking = Completer<void>();
    final accepted = await _speech.speak(text);
    if (accepted == 0 && identical(_speaking, speaking)) {
      _speaking = null;
      throw Exception('The voice did not start');
    }
    if (identical(_speaking, speaking)) onPart?.call(0);
    return speaking.future;
  }

  @override
  void prepare(String text, {double? speed}) {}

  @override
  Future<void> stop() async {
    await _speech.stop();
    _finish();
    await WakelockPlus.disable();
  }
}
