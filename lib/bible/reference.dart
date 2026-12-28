import 'package:meta/meta.dart';

import 'book.dart';

/// A place in the Bible, independent of translation.
@immutable
class Reference {
  const Reference(this.book, this.chapter, [this.verse]);

  /// Parses `PSA.23` or `PSA.23.1`. Returns null when the text is malformed or
  /// the chapter does not exist.
  static Reference? tryParse(String text) {
    final match = _pattern.firstMatch(text);
    if (match == null) return null;
    final book = Book.fromCode(match[1]!);
    final chapter = int.parse(match[2]!);
    final verse = match[3] == null ? null : int.parse(match[3]!);
    if (book == null || chapter < 1 || chapter > book.chapterCount) return null;
    if (verse == 0) return null;
    return Reference(book, chapter, verse);
  }

  static final _pattern = RegExp(
    r'^([1-3]?[A-Za-z]{2,3})\.(\d{1,3})(?:\.(\d{1,3}))?$',
  );

  final Book book;
  final int chapter;
  final int? verse;

  String get title => verse == null
      ? book.chapterTitle(chapter)
      : book.chapterCount == 1
      ? '${book.title} $verse'
      : '${book.chapterTitle(chapter)}:$verse';

  Reference get wholeChapter => Reference(book, chapter);

  @override
  bool operator ==(Object other) =>
      other is Reference &&
      other.book == book &&
      other.chapter == chapter &&
      other.verse == verse;

  @override
  int get hashCode => Object.hash(book, chapter, verse);

  @override
  String toString() => [book.code, chapter, ?verse].join('.');
}
