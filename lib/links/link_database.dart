import 'package:sqlite3/sqlite3.dart';

import '../bible/bible_database.dart';
import '../bible/book.dart';
import '../bible/reference.dart';

/// A chapter that others lead to, with its strongest link.
class LinkedChapter {
  const LinkedChapter({required this.strongest, required this.votes});

  /// The verse with the most votes among the links into this chapter.
  final Reference strongest;

  /// Votes on all links into this chapter together.
  final int votes;

  Reference get chapter => strongest.wholeChapter;
}

/// Read-only access to the links between verses, built by
/// `tool/build_links_db.dart`.
class LinkDatabase {
  LinkDatabase.open(String path)
    : _db = sqlite3.open(path, mode: OpenMode.readOnly);

  final Database _db;

  /// Other chapters that the verses of [place] link to, most votes first.
  List<LinkedChapter> chaptersFrom(Reference place, {int limit = 10}) {
    final chapter = BibleDatabase.verseId(place.book, place.chapter, 0);
    return [
      // SQLite takes `to_verse` from the row that holds the maximum.
      for (final row in _db.select(
        'SELECT to_verse, max(votes), sum(votes) AS total FROM links '
        'WHERE from_verse BETWEEN ?1 AND ?1 + 999 '
        'AND to_verse NOT BETWEEN ?1 AND ?1 + 999 '
        'GROUP BY to_verse / 1000 ORDER BY total DESC, to_verse LIMIT ?2',
        [chapter, limit],
      ))
        LinkedChapter(
          strongest: _reference(row['to_verse'] as int),
          votes: row['total'] as int,
        ),
    ];
  }

  void close() => _db.close();

  static Reference _reference(int id) =>
      Reference(Book.values[id ~/ 1000000 - 1], id ~/ 1000 % 1000, id % 1000);
}
