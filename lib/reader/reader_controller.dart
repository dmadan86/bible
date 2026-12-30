import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bible/book.dart';
import '../bible/reference.dart';
import '../settings/settings.dart';

@immutable
class ReaderState {
  const ReaderState({
    required this.place,
    this.verses = const [],
    this.used = false,
    this.jumps = 0,
  });

  /// Chapter at the top of the screen.
  final Reference place;

  /// The selected verses, in order. All of them are in one chapter.
  final List<Reference> verses;

  /// Whether something has been done with [verses] since they were selected.
  final bool used;

  /// The first of them.
  Reference? get selected => verses.firstOrNull;

  /// Goes up whenever the reader is sent somewhere, as opposed to arriving by
  /// scrolling, so the page knows when it has to move.
  final int jumps;
}

class ReaderController extends Notifier<ReaderState> {
  static const _key = 'last_place';

  @override
  ReaderState build() {
    final saved = ref.watch(preferenceStoreProvider).read(_key);
    return ReaderState(
      place:
          (saved == null ? null : Reference.tryParse(saved)) ??
          const Reference(Book.psalms, 23),
    );
  }

  /// Opens a chapter, or a verse, which is then selected.
  void goTo(Reference place) {
    _set(
      ReaderState(
        place: place.wholeChapter,
        verses: [if (place.verse != null) place],
        jumps: state.jumps + 1,
      ),
    );
  }

  /// Records the chapter the reader has moved to by hand.
  void arrivedAt(Reference place) {
    if (place == state.place) return;
    _set(
      ReaderState(
        place: place,
        verses: state.verses,
        used: state.used,
        jumps: state.jumps,
      ),
    );
  }

  /// Adds a verse to the selection or takes it out. One in another chapter
  /// starts a new selection. So does one tapped after something was done with
  /// the others, which would otherwise be changed along with it.
  void toggleVerse(Reference verse) {
    final selected = state.verses.contains(verse);
    if (state.used && !selected) return _select([verse]);
    final others = [
      if (state.selected?.wholeChapter == verse.wholeChapter)
        for (final other in state.verses)
          if (other != verse) other,
    ];
    _select([
      ...others.where((other) => other.verse! < verse.verse!),
      if (!selected) verse,
      ...others.where((other) => other.verse! > verse.verse!),
    ], used: state.used);
  }

  /// Something was done with the selected verses.
  void useSelection() => _select(state.verses, used: true);

  void clearSelection() => _select(const []);

  void _select(List<Reference> verses, {bool used = false}) =>
      state = ReaderState(
        place: state.place,
        verses: verses,
        used: used,
        jumps: state.jumps,
      );

  void _set(ReaderState next) {
    state = next;
    ref.read(preferenceStoreProvider).write(_key, '${next.place}');
  }
}

final readerProvider = NotifierProvider<ReaderController, ReaderState>(
  ReaderController.new,
);
