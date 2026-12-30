import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bible/bible_providers.dart';
import '../bible/chapter.dart';
import '../reader/passage.dart';
import 'moments.dart';

/// The words of a [VersePick] in one translation.
@immutable
class MomentText {
  const MomentText(this.passage, this.translation);

  final Passage passage;

  /// The short name of the translation.
  final String translation;

  /// The verses as running text, without the printed paragraph signs.
  String get text =>
      passage.verses.map((verse) => Verse.spoken(verse.text)).join(' ').trim();

  /// "Psalm 23:1 · KJV"
  String get place => '${passage.title} · $translation';
}

/// The words of a verse, by the [VersePick.id], in the chosen translation.
/// Some translations hold only a part of the Bible. What they lack comes from
/// the first translation of the app.
final momentTextProvider = FutureProvider.family<MomentText, String>((
  ref,
  id,
) async {
  final verses = VersePick.parse(id).verses;
  final translation = await ref.watch(currentTranslationProvider.future);
  final chosen = Passage.of(await ref.watch(bibleProvider.future), verses);
  if (chosen.verses.isNotEmpty) {
    return MomentText(chosen, translation.abbreviation);
  }
  final store = ref.watch(bibleStoreProvider);
  final own = (await store.translations()).first;
  final bible = await store.open(own);
  try {
    return MomentText(Passage.of(bible, verses), own.abbreviation);
  } finally {
    bible.close();
  }
});
