import 'book.dart';
import 'reference.dart';

/// Chapters of the whole Bible as one run, numbered from 0.
abstract final class Canon {
  static final List<int> _firstChapter = () {
    var next = 0;
    return [
      for (final book in Book.values)
        (next += book.chapterCount) - book.chapterCount,
    ];
  }();

  static final int chapterCount =
      _firstChapter.last + Book.values.last.chapterCount;

  static int indexOf(Reference place) =>
      _firstChapter[place.book.index] + place.chapter - 1;

  static Reference chapterAt(int index) {
    RangeError.checkValidIndex(index, null, 'index', chapterCount);
    var book = 0;
    while (book + 1 < _firstChapter.length &&
        _firstChapter[book + 1] <= index) {
      book++;
    }
    return Reference(Book.values[book], index - _firstChapter[book] + 1);
  }
}
