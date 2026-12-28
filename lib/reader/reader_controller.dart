import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bible/book.dart';
import '../bible/reference.dart';
import '../settings/settings.dart';

@immutable
class ReaderState {
  const ReaderState({required this.place, this.selected, this.jumps = 0});

  /// Chapter at the top of the screen.
  final Reference place;
  final Reference? selected;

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
        selected: place.verse == null ? null : place,
        jumps: state.jumps + 1,
      ),
    );
  }

  /// Records the chapter the reader has moved to by hand.
  void arrivedAt(Reference place) {
    if (place == state.place) return;
    _set(
      ReaderState(place: place, selected: state.selected, jumps: state.jumps),
    );
  }

  void toggleVerse(Reference verse) {
    state = ReaderState(
      place: state.place,
      selected: state.selected == verse ? null : verse,
      jumps: state.jumps,
    );
  }

  void _set(ReaderState next) {
    state = next;
    ref.read(preferenceStoreProvider).write(_key, '${next.place}');
  }
}

final readerProvider = NotifierProvider<ReaderController, ReaderState>(
  ReaderController.new,
);
