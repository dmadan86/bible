import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../bible/bible_providers.dart';
import '../device/voice.dart';
import '../settings/settings.dart';
import 'clip_player.dart';
import 'pack_voice.dart';
import 'voice_engine.dart';
import 'voice_files.dart';
import 'voice_pack.dart';

/// What is known about the packs on this device.
@immutable
class VoicesState {
  const VoicesState({this.ready = const {}, this.progress = const {}});

  final Set<VoicePack> ready;

  /// Packs that are being downloaded, and how far they are, from 0 to 1.
  final Map<VoicePack, double> progress;
}

class VoicesController extends AsyncNotifier<VoicesState> {
  final _downloads = <VoicePack, StreamSubscription<double>>{};

  VoiceFiles get _files => ref.read(voiceFilesProvider);

  @override
  Future<VoicesState> build() async {
    ref.onDispose(() {
      for (final download in _downloads.values) {
        download.cancel();
      }
    });
    return VoicesState(ready: await _files.installed());
  }

  void _set({Set<VoicePack>? ready, Map<VoicePack, double>? progress}) {
    final now = state.requireValue;
    state = AsyncData(
      VoicesState(
        ready: ready ?? now.ready,
        progress: progress ?? now.progress,
      ),
    );
  }

  /// False when the download did not succeed. One that is cancelled never
  /// returns.
  Future<bool> download(VoicePack pack) async {
    if (_downloads.containsKey(pack)) return true;
    void ended() {
      _downloads.remove(pack);
      _set(progress: {...state.requireValue.progress}..remove(pack));
    }

    final done = Completer<bool>();
    _set(progress: {...state.requireValue.progress, pack: 0});
    _downloads[pack] = _files
        .download(pack)
        .listen(
          (part) =>
              _set(progress: {...state.requireValue.progress, pack: part}),
          onError: (Object _) {
            ended();
            done.complete(false);
          },
          onDone: () {
            if (done.isCompleted) return;
            ended();
            _set(ready: {...state.requireValue.ready, pack});
            done.complete(true);
          },
          cancelOnError: true,
        );
    return done.future;
  }

  Future<void> cancel(VoicePack pack) async {
    final download = _downloads.remove(pack);
    _set(progress: {...state.requireValue.progress}..remove(pack));
    await download?.cancel();
  }

  /// Goes back to the voice of the device if it was this pack's turn.
  Future<void> delete(VoicePack pack) async {
    final chosen = VoiceChoice.parse(ref.read(settingsProvider).voice);
    if (chosen?.pack == pack) {
      ref.read(settingsProvider.notifier).setVoice(null);
    }
    _set(ready: {...state.requireValue.ready}..remove(pack));
    await _files.delete(pack);
  }
}

final voicesProvider = AsyncNotifierProvider<VoicesController, VoicesState>(
  VoicesController.new,
);

/// The engine reads files, not assets.
Future<String> _wordList() async {
  final folder = await getApplicationSupportDirectory();
  final file = File(p.join(folder.path, 'voice_words.txt'));
  final words = await rootBundle.load('assets/voices/words.txt');
  if (!await file.exists() || await file.length() != words.lengthInBytes) {
    await file.writeAsBytes(Uint8List.sublistView(words), flush: true);
  }
  return file.path;
}

Future<Directory> _workFolder() async {
  final folder = await getTemporaryDirectory();
  return Directory(p.join(folder.path, 'spoken')).create(recursive: true);
}

/// The voice that was chosen, or that of the device while it is not there.
final voiceProvider = Provider<Voice>((ref) {
  final locale = ref.watch(
    currentTranslationProvider.select((t) => t.value?.locale ?? 'en'),
  );
  // The voices to download only know English.
  if (locale != 'en') return DeviceVoice(locale);
  final choice = VoiceChoice.parse(
    ref.watch(settingsProvider.select((s) => s.voice)),
  );
  if (choice == null) return DeviceVoice();
  final ready = ref.watch(
    voicesProvider.select((s) => s.value?.ready.contains(choice.pack) ?? false),
  );
  if (!ready) return DeviceVoice();
  final voice = PackVoice(
    choice: choice,
    player: ref.watch(clipPlayerProvider),
    workFolder: _workFolder,
    load: () async => SherpaEngine.load(
      choice.pack,
      folder: (await ref.read(voiceFilesProvider).folderOf(choice.pack)).path,
      words: await _wordList(),
    ),
  );
  ref.onDispose(() => voice.close().ignore());
  return voice;
});
