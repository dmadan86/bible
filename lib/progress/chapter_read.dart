import 'dart:math';

import 'package:meta/meta.dart';

/// Which verses of a chapter have been read, and out of how many. Written as
/// `1-12,16/31`.
@immutable
class ChapterRead {
  const ChapterRead(this.verses, this.count);

  /// Null when [text] makes no sense.
  static ChapterRead? parse(String text) {
    final match = RegExp(r'^([\d,-]+)/(\d{1,3})$').firstMatch(text);
    final count = int.tryParse(match?[2] ?? '') ?? 0;
    if (count < 1 || count > _most) return null;
    final verses = <int>{};
    for (final range in match![1]!.split(',')) {
      final ends = range.split('-').map(int.tryParse).toList();
      final (first, last) = (ends.first, ends.last);
      if (ends.length > 2 || first == null || last == null) return null;
      if (first < 1 || last < first || last > _most) return null;
      verses.addAll([for (var verse = first; verse <= last; verse++) verse]);
    }
    return ChapterRead(verses, count);
  }

  /// Psalm 119 is the longest chapter.
  static const _most = 176;

  final Set<int> verses;
  final int count;

  /// From 0 to 1.
  double get part => min(1, verses.length / count);

  bool get isWhole => verses.length >= count;

  ChapterRead joinedWith(ChapterRead other) =>
      ChapterRead({...verses, ...other.verses}, max(count, other.count));

  @override
  String toString() {
    final sorted = verses.toList()..sort();
    final ranges = <String>[];
    for (var i = 0; i < sorted.length; i++) {
      final first = sorted[i];
      while (i + 1 < sorted.length && sorted[i + 1] == sorted[i] + 1) {
        i++;
      }
      ranges.add(first == sorted[i] ? '$first' : '$first-${sorted[i]}');
    }
    return '${ranges.join(',')}/$count';
  }

  @override
  bool operator ==(Object other) =>
      other is ChapterRead && other.toString() == toString();

  @override
  int get hashCode => toString().hashCode;
}
