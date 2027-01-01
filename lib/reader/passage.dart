import '../bible/bible_database.dart';
import '../bible/chapter.dart';
import '../bible/reference.dart';

/// The selected verses of one chapter, as one translation prints them.
class Passage {
  const Passage._(this.place, this._numbers, this.verses);

  /// [selected] are verses of the same chapter, in order. What [bible] leaves
  /// out is still in the title, but has no words.
  factory Passage.of(BibleDatabase? bible, List<Reference> selected) {
    final place = selected.first.wholeChapter;
    final printed =
        bible?.chapter(place.book, place.chapter).verses ?? const [];
    // Joined verses are found once for each of their numbers.
    final found = <Verse>{};
    final numbers = <(int, int)>[];
    for (final reference in selected) {
      final number = reference.verse!;
      final verse = printed
          .where((v) => v.number <= number && v.last >= number)
          .firstOrNull;
      if (verse != null && !found.add(verse)) continue;
      numbers.add((verse?.number ?? number, verse?.last ?? number));
    }
    return Passage._(place, numbers, [...found]);
  }

  /// The chapter.
  final Reference place;
  final List<(int, int)> _numbers;
  final List<Verse> verses;

  /// Where the passage begins.
  Reference get first =>
      Reference(place.book, place.chapter, _numbers.first.$1);

  /// "Psalm 23:4", or "Psalm 23:1–3, 5" for several.
  String get title {
    final runs = <(int, int)>[];
    for (final (first, last) in _numbers) {
      if (runs.lastOrNull case (final start, final end) when first == end + 1) {
        runs.last = (start, last);
      } else {
        runs.add((first, last));
      }
    }
    final numbers = [
      for (final (first, last) in runs)
        first == last ? '$first' : '$first–$last',
    ].join(', ');
    return place.book.chapterCount == 1
        ? '${place.book.title} $numbers'
        : '${place.title}:$numbers';
  }

  String get text => verses.map((verse) => verse.text).join('\n');

  /// To send to others, with where it is from.
  String signed(String translation) => '$text\n$title ($translation)';
}
