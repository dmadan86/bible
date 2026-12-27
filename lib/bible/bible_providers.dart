import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../settings/settings.dart';
import 'bible_database.dart';
import 'bible_store.dart';

final bibleStoreProvider = Provider<BibleStore>(
  (ref) => BundledBibleStore(directory: getApplicationCacheDirectory),
);

final translationsProvider = FutureProvider<List<Translation>>(
  (ref) => ref.watch(bibleStoreProvider).translations(),
);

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
