import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';

import '../bible/reference.dart';
import 'bookmark.dart';
import 'user_database.dart';

/// What the reader has left on one verse.
@immutable
class VerseMarks {
  const VerseMarks({
    this.highlighted = false,
    this.bookmark,
    this.note = '',
    this.highlightedAt,
    this.bookmarkedAt,
    this.notedAt,
  });

  static const none = VerseMarks();

  final bool highlighted;

  /// Null while there is no bookmark.
  final BookmarkLook? bookmark;
  final String note;

  /// When each mark was made. Later changes to it don't count.
  final DateTime? highlightedAt;
  final DateTime? bookmarkedAt;
  final DateTime? notedAt;

  bool get bookmarked => bookmark != null;

  bool get hasNote => note.isNotEmpty;

  bool get isEmpty => !highlighted && !bookmarked && !hasNote;

  /// When the newest of the marks was made.
  DateTime? get newestAt => [
    highlightedAt,
    bookmarkedAt,
    notedAt,
  ].nonNulls.fold(null, (a, b) => a == null || b.isAfter(a) ? b : a);

  /// For screen readers.
  String? get spokenBookmark => switch (bookmark) {
    null => null,
    BookmarkLook.plain => 'Bookmarked.',
    final look => 'Bookmarked, ${look.label}.',
  };

  @override
  bool operator ==(Object other) =>
      other is VerseMarks &&
      other.highlighted == highlighted &&
      other.bookmark == bookmark &&
      other.note == note &&
      other.highlightedAt == highlightedAt &&
      other.bookmarkedAt == bookmarkedAt &&
      other.notedAt == notedAt;

  @override
  int get hashCode => Object.hash(
    highlighted,
    bookmark,
    note,
    highlightedAt,
    bookmarkedAt,
    notedAt,
  );
}

/// Marks by verse. They belong to the place, so they show in every translation.
class MarksController extends Notifier<Map<Reference, VerseMarks>> {
  @override
  Map<Reference, VerseMarks> build() => ref.watch(userDatabaseProvider).marks();

  VerseMarks _of(Reference verse) => state[verse] ?? VerseMarks.none;

  void toggleHighlight(Reference verse) => _change(
    verse,
    (database) => database.setHighlighted(verse, !_of(verse).highlighted),
  );

  /// Adds a bookmark that looks like the last one made.
  void addBookmark(Reference verse) {
    final newest = state.values
        .where((marks) => marks.bookmarked)
        .fold<VerseMarks?>(
          null,
          (a, b) =>
              a == null || b.bookmarkedAt!.isAfter(a.bookmarkedAt!) ? b : a,
        );
    setBookmark(verse, newest?.bookmark ?? BookmarkLook.plain);
  }

  void setBookmark(Reference verse, BookmarkLook look) {
    if (look == _of(verse).bookmark) return;
    _change(verse, (database) => database.setBookmark(verse, look));
  }

  void removeBookmark(Reference verse) =>
      _change(verse, (database) => database.removeBookmark(verse));

  void setNote(Reference verse, String text) {
    final note = text.trim().isEmpty ? '' : text;
    if (note == _of(verse).note) return;
    _change(verse, (database) => database.setNote(verse, note));
  }

  void _change(Reference verse, void Function(UserDatabase database) write) {
    final database = ref.read(userDatabaseProvider);
    write(database);
    state = {...state, verse: database.marksOn(verse)};
  }
}

final marksProvider =
    NotifierProvider<MarksController, Map<Reference, VerseMarks>>(
      MarksController.new,
    );
