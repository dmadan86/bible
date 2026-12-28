import '../bible/book.dart';
import '../bible/reference.dart';

final _pattern = RegExp(
  r'^([1-3]?\s*[a-z][a-z ]*?)\.?\s*(\d{1,3})?(?:\s*[:. ]\s*(\d{1,3}))?$',
);

/// Reads a place as people type it: "john 3:16", "1 cor 13", "ps 23". Null
/// when the text is not a place. A book may be cut short only when a chapter
/// follows, since "gen" alone is more likely the start of a word.
Reference? parseTypedReference(String typed) {
  final match = _pattern.firstMatch(typed.trim().toLowerCase());
  if (match == null) return null;
  final name = match[1]!.replaceAll(' ', '');
  final first = match[2] == null ? null : int.parse(match[2]!);
  final second = match[3] == null ? null : int.parse(match[3]!);
  if (first == null && second != null) return null;
  final book = _book(name, whole: first == null);
  if (book == null) return null;
  // The books of one chapter are quoted by verse alone: "jude 5".
  final (chapter, verse) = book.chapterCount == 1 && second == null
      ? (1, first)
      : (first ?? 1, second);
  if (chapter < 1 || chapter > book.chapterCount || verse == 0) return null;
  return Reference(book, chapter, verse);
}

Book? _book(String name, {required bool whole}) {
  String plain(String title) => title.replaceAll(' ', '').toLowerCase();
  for (final book in Book.values) {
    if (plain(book.title) == name ||
        plain(book.chapterTitle(1)) == '${name}1') {
      return book;
    }
  }
  if (whole || name.length < 2) return null;
  return Book.fromCode(name.toUpperCase()) ??
      Book.values
          .where((book) => plain(book.title).startsWith(name))
          .firstOrNull;
}
