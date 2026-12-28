import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../settings/settings.dart';
import '../bible_providers.dart';
import '../translation.dart';
import 'translation_files.dart';

/// All translations that can be downloaded, in the order of their languages.
final catalogueProvider = FutureProvider<List<Translation>>(
  (ref) => ref.watch(bibleStoreProvider).catalogue(),
);

/// What is known about the downloaded translations.
@immutable
class WorldState {
  const WorldState({this.ready = const {}, this.progress = const {}});

  /// Ids of those that are on this device.
  final Set<String> ready;

  /// Those that are being downloaded, and how far they are, from 0 to 1.
  final Map<String, double> progress;
}

class WorldController extends AsyncNotifier<WorldState> {
  final _downloads = <String, StreamSubscription<double>>{};

  TranslationFiles get _files => ref.read(translationFilesProvider);

  @override
  Future<WorldState> build() async {
    ref.onDispose(() {
      for (final download in _downloads.values) {
        download.cancel();
      }
    });
    return WorldState(ready: await _files.installed());
  }

  void _set({Set<String>? ready, Map<String, double>? progress}) {
    final now = state.requireValue;
    state = AsyncData(
      WorldState(ready: ready ?? now.ready, progress: progress ?? now.progress),
    );
  }

  /// False when the download did not succeed. One that is cancelled never
  /// returns.
  Future<bool> download(Translation translation) async {
    final id = translation.id;
    if (_downloads.containsKey(id)) return true;
    void ended() {
      _downloads.remove(id);
      _set(progress: {...state.requireValue.progress}..remove(id));
    }

    final done = Completer<bool>();
    _set(progress: {...state.requireValue.progress, id: 0});
    _downloads[id] = _files
        .download(translation)
        .listen(
          (part) => _set(progress: {...state.requireValue.progress, id: part}),
          onError: (Object _) {
            ended();
            done.complete(false);
          },
          onDone: () {
            if (done.isCompleted) return;
            ended();
            _set(ready: {...state.requireValue.ready, id});
            done.complete(true);
          },
          cancelOnError: true,
        );
    return done.future;
  }

  Future<void> cancel(Translation translation) async {
    final download = _downloads.remove(translation.id);
    _set(progress: {...state.requireValue.progress}..remove(translation.id));
    await download?.cancel();
  }

  /// Goes back to the first translation of the app if this one was open.
  Future<void> delete(Translation translation) async {
    if (ref.read(settingsProvider).translationId == translation.id) {
      final first = (await ref.read(bibleStoreProvider).translations()).first;
      ref.read(settingsProvider.notifier).setTranslation(first.id);
      // Closes the file, which Windows does not delete while it is open.
      await ref.read(bibleProvider.future);
    }
    _set(ready: {...state.requireValue.ready}..remove(translation.id));
    await _files.delete(translation);
  }
}

final worldProvider = AsyncNotifierProvider<WorldController, WorldState>(
  WorldController.new,
);
