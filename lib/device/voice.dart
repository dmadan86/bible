import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// Something that reads aloud.
abstract interface class Voice {
  /// Gets ready to speak at [speed], where 1 is normal, and keeps the screen
  /// on. False when there is no English voice.
  Future<bool> start(double speed);

  /// Returns when [text] has been spoken, or cut short by [stop].
  Future<void> speak(String text);

  /// Says that [text] comes next, so that a voice that needs time can begin.
  void prepare(String text);

  /// Falls silent, and lets the screen go off again.
  Future<void> stop();
}

/// The voice that is built into the device.
class DeviceVoice implements Voice {
  late final _speech = FlutterTts()
    ..setCompletionHandler(_finish)
    ..setErrorHandler((message) {
      final speaking = _speaking;
      _speaking = null;
      speaking?.completeError(Exception('$message'));
    });

  Completer<void>? _speaking;

  void _finish() {
    final speaking = _speaking;
    _speaking = null;
    speaking?.complete();
  }

  @override
  Future<bool> start(double speed) async {
    final language = await _language();
    if (language == null) return false;
    await _speech.setLanguage(language);
    await _speech.setSpeechRate(rateFor(speed, defaultTargetPlatform));
    // Heard with the iPhone's silent switch on, as other audio is.
    await _speech.setIosAudioCategory(
      IosTextToSpeechAudioCategory.playback,
      const [],
      IosTextToSpeechAudioMode.spokenAudio,
    );
    await WakelockPlus.enable();
    return true;
  }

  /// English as spoken where the reader lives, if there is a voice for it.
  Future<String?> _language() async {
    final locale = PlatformDispatcher.instance.locale;
    for (final language in {
      if (locale.languageCode == 'en') locale.toLanguageTag(),
      'en-US',
      'en-GB',
    }) {
      if (await _speech.isLanguageAvailable(language) == true) return language;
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
  Future<void> speak(String text) async {
    final speaking = _speaking = Completer<void>();
    // Other audio turns down while this speaks.
    final accepted = await _speech.speak(text, focus: true);
    if (accepted == 0 && identical(_speaking, speaking)) {
      _speaking = null;
      throw Exception('The voice did not start');
    }
    return speaking.future;
  }

  @override
  void prepare(String text) {}

  @override
  Future<void> stop() async {
    await _speech.stop();
    _finish();
    await WakelockPlus.disable();
  }
}
