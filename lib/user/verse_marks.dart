import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';

import '../bible/reference.dart';
import 'user_database.dart';

/// What the reader has left on one verse.
@immutable
class VerseMarks {
  const VerseMarks({
    this.highlighted = false,
    this.bookmarked = false,
    this.note = '',
  });

  static const none = VerseMarks();

  final bool highlighted;
  final bool bookmarked;
  final String note;

  bool get hasNote => note.isNotEmpty;

  VerseMarks copyWith({bool? highlighted, bool? bookmarked, String? note}) =>
      VerseMarks(
        highlighted: highlighted ?? this.highlighted,
        bookmarked: bookmarked ?? this.bookmarked,
        note: note ?? this.note,
      );

  @override
  bool operator ==(Object other) =>
      other is VerseMarks &&
      other.highlighted == highlighted &&
      other.bookmarked == bookmarked &&
      other.note == note;

  @override
  int get hashCode => Object.hash(highlighted, bookmarked, note);
}

/// Marks by verse. They belong to the place, so they show in every translation.
class MarksController extends Notifier<Map<Reference, VerseMarks>> {
  @override
  Map<Reference, VerseMarks> build() => ref.watch(userDatabaseProvider).marks();

  VerseMarks _of(Reference verse) => state[verse] ?? VerseMarks.none;

  void toggleHighlight(Reference verse) {
    final on = !_of(verse).highlighted;
    ref.read(userDatabaseProvider).setHighlighted(verse, on);
    _set(verse, _of(verse).copyWith(highlighted: on));
  }

  void toggleBookmark(Reference verse) {
    final on = !_of(verse).bookmarked;
    ref.read(userDatabaseProvider).setBookmarked(verse, on);
    _set(verse, _of(verse).copyWith(bookmarked: on));
  }

  void setNote(Reference verse, String text) {
    final note = text.trim().isEmpty ? '' : text;
    if (note == _of(verse).note) return;
    ref.read(userDatabaseProvider).setNote(verse, note);
    _set(verse, _of(verse).copyWith(note: note));
  }

  void _set(Reference verse, VerseMarks marks) =>
      state = {...state, verse: marks};
}

final marksProvider =
    NotifierProvider<MarksController, Map<Reference, VerseMarks>>(
      MarksController.new,
    );
