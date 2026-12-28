import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../links/link_database.dart';
import '../settings/settings.dart';
import 'bible_database.dart';
import 'bible_store.dart';
import 'world/translation_files.dart';
import 'world/world_translations.dart';

final bibleStoreProvider = Provider<BibleStore>(
  (ref) => BundledBibleStore(
    directory: getApplicationCacheDirectory,
    files: ref.watch(translationFilesProvider),
  ),
);

/// The translations that can be read now: those of the app, then downloads.
final translationsProvider = FutureProvider<List<Translation>>((ref) async {
  final store = ref.watch(bibleStoreProvider);
  final own = await store.translations();
  if (!ref.watch(languagesAvailableProvider)) return own;
  final ready = await ref.watch(
    worldProvider.selectAsync((world) => world.ready),
  );
  if (ready.isEmpty) return own;
  return [
    ...own,
    for (final translation in await ref.watch(catalogueProvider.future))
      if (ready.contains(translation.id)) translation,
  ];
});

/// The translation chosen in settings, or the first one if it is gone.
final currentTranslationProvider = FutureProvider<Translation>((ref) async {
  final id = ref.watch(settingsProvider.select((s) => s.translationId));
  final all = await ref.watch(translationsProvider.future);
  return all.firstWhere((t) => t.id == id, orElse: () => all.first);
});

final bibleProvider = FutureProvider<BibleDatabase>((ref) async {
  final store = ref.watch(bibleStoreProvider);
  final database = await store.open(
    await ref.watch(currentTranslationProvider.future),
  );
  ref.onDispose(database.close);
  return database;
});

final linksProvider = FutureProvider<LinkDatabase>((ref) async {
  final links = await ref.watch(bibleStoreProvider).openLinks();
  ref.onDispose(links.close);
  return links;
});
