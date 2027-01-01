import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../ads/ad_rules.dart';
import '../bible/world/translation_files.dart';
import '../moments/moments.dart';
import '../settings/settings.dart';
import 'content.dart';
import 'content_files.dart';

final contentFilesProvider = Provider<ContentFiles?>(
  (ref) => ContentFiles.fromBuild(),
);

/// The pictures that are part of the app, by the names covers use.
final _photosInApp = FutureProvider<Set<String>>((ref) async {
  final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
  return {
    for (final asset in manifest.listAssets())
      if (asset.startsWith('assets/') && asset.endsWith('.jpg'))
        asset.substring('assets/'.length, asset.length - '.jpg'.length),
  };
});

/// The content the app came with, or what replaced it since.
class ContentController extends AsyncNotifier<Content> {
  static const pause = Duration(hours: 6);
  static const _checkedKey = 'content_checked';

  static Future<Map<String, Object?>> _asset(String name) async {
    final data = await rootBundle.load('assets/content/$name.json');
    return jsonDecode(utf8.decode(Uint8List.sublistView(data)))
        as Map<String, Object?>;
  }

  @override
  Future<Content> build() async {
    final [online, moments, collections, threads] = await Future.wait([
      for (final name in ['online', 'moments', 'collections', 'threads'])
        _asset(name),
    ]);
    final own = Content.fromJson({
      ...online,
      'moments': moments,
      'collections': collections,
      'threads': threads,
    });
    final files = ref.watch(contentFilesProvider);
    if (files == null) return own;
    try {
      final newer = await files.stored();
      // An update of the app may bring something newer than what was fetched.
      if (newer == null || newer.version <= own.version) return own;
      files.tidy(newer).ignore();
      return await _withPhotos(newer, files);
    } on Object {
      // The app always has what it came with.
      return own;
    }
  }

  /// Looks for newer content, at most every few hours.
  Future<void> refresh() async {
    final files = ref.read(contentFilesProvider);
    if (files == null) return;
    final store = ref.read(preferenceStoreProvider);
    final now = ref.read(clockProvider)();
    final checked = DateTime.tryParse(store.read(_checkedKey) ?? '');
    if (checked != null && now.difference(checked).abs() < pause) return;
    final current = await future;
    final photos = await ref.read(_photosInApp.future);
    final newer = await files.fetch(
      version: current.version,
      isInApp: photos.contains,
    );
    store.write(_checkedKey, now.toIso8601String());
    if (newer == null) return;
    final ready = await _withPhotos(newer, files);
    if (ref.mounted) state = AsyncData(ready);
  }

  Future<Content> _withPhotos(Content content, ContentFiles files) async {
    if (content.photos.isEmpty) return content;
    final inApp = await ref.read(_photosInApp.future);
    return content.withPhotoPaths({
      for (final MapEntry(:key, :value) in content.photos.entries)
        if (!inApp.contains(key)) key: await files.pathOf(value),
    });
  }
}

final contentProvider = AsyncNotifierProvider<ContentController, Content>(
  ContentController.new,
);

/// Looks for newer content while the app is used.
final contentUpdater = Provider<void>((ref) {
  if (ref.watch(contentFilesProvider) == null) return;
  Timer? wait;
  ref
    ..onDispose(() => wait?.cancel())
    ..listen(visitProvider, (_, _) {
      wait?.cancel();
      // Not while the app is opening. Without a connection there is another
      // chance at the next visit.
      wait = Timer(
        const Duration(seconds: 4),
        () => ref.read(contentProvider.notifier).refresh().ignore(),
      );
    }, fireImmediately: true);
});

/// What was turned off from afar.
final offProvider = Provider<Set<Feature>>(
  (ref) => ref.watch(contentProvider).value?.off ?? const {},
);

/// Whether Bibles in other languages can be looked for. Those that are on the
/// device stay.
final languagesOfferedProvider = Provider<bool>(
  (ref) =>
      ref.watch(languagesAvailableProvider) &&
      !ref.watch(offProvider).contains(Feature.languages),
);

/// The notice to show now, or null.
class _NoticeController extends Notifier<Notice?> {
  static const _closedKey = 'notice_closed';

  @override
  Notice? build() {
    final notice = ref.watch(
      contentProvider.select((content) => content.value?.notice),
    );
    if (notice == null) return null;
    final closed = ref.watch(preferenceStoreProvider).read(_closedKey);
    final over = !ref.watch(visitProvider).isBefore(notice.until);
    return over || closed == notice.id ? null : notice;
  }

  void close() {
    if (state case final notice?) {
      ref.read(preferenceStoreProvider).write(_closedKey, notice.id);
      state = null;
    }
  }
}

final noticeProvider = NotifierProvider<_NoticeController, Notice?>(
  _NoticeController.new,
);
