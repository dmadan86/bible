import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bible/bible_providers.dart';
import '../bible/reference.dart';
import '../device/frame_log.dart';
import '../user/reading_progress.dart';
import 'cover_card.dart';

/// "Pick up where you left off", last read first.
final continueReadingProvider = Provider<List<Cover>>(
  (ref) => [
    for (final place in ref.watch(readingProgressProvider))
      Cover.chapter(
        place,
        tag: place.title,
        meta: '${place.chapter} of ${place.book.chapterCount}',
      ),
  ],
);

typedef RelatedShelf = ({Reference source, List<Cover> covers});

/// "Because you read ...": where the links from the last chapter read lead.
/// Null until something has been read.
final relatedProvider = FutureProvider<RelatedShelf?>((ref) async {
  final source = ref.watch(
    readingProgressProvider.select((places) => places.firstOrNull),
  );
  if (source == null) return null;
  final bible = await ref.watch(bibleProvider.future);
  final links = await ref.watch(linksProvider.future);
  return FrameLog.time(
    'links',
    () => (
      source: source,
      covers: [
        for (final linked in links.chaptersFrom(source))
          Cover.chapter(
            linked.chapter,
            tag: linked.strongest.title,
            meta: _verses(bible.verseCount(linked.chapter)),
            openAt: linked.strongest,
          ),
      ],
    ),
  );
});

String _verses(int count) => count == 1 ? '1 verse' : '$count verses';

/// "Top 10 in India this week" needs real numbers from a server. Until there
/// are some it stays off, and no ranking is made up.
const topTenEnabled = bool.fromEnvironment('TOP_TEN_SHELF');

final topTenProvider = Provider<List<Cover>>((ref) => const []);
