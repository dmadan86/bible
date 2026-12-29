import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bible/bible_providers.dart';
import '../bible/chapter.dart';
import '../device/now_playing.dart';
import '../settings/settings.dart';
import 'listen_controller.dart';

/// Where in time the verses of a chapter are. No voice tells how long it will
/// take, so this goes by the letters, and is set right with every verse.
class ChapterTimes {
  ChapterTimes(this.verses, {required double speed})
    : _letter = Duration(microseconds: (_normal / speed).round());

  static const _normal = 72000;

  final List<Verse> verses;
  final Duration _letter;

  Duration _of(Verse verse) =>
      _letter * ListenController.spokenText(verse).length;

  Duration get length =>
      verses.fold(Duration.zero, (sum, verse) => sum + _of(verse));

  Duration startOf(int? number) => verses
      .takeWhile((verse) => verse.last < (number ?? 1))
      .fold(Duration.zero, (sum, verse) => sum + _of(verse));

  /// The verse that is read at [time].
  int verseAt(Duration time) {
    var end = Duration.zero;
    for (final verse in verses) {
      end += _of(verse);
      if (time < end) return verse.number;
    }
    return verses.last.number;
  }
}

/// Keeps the player of the system in step with [listenProvider], and does what
/// is tapped there.
final playerLinkProvider = Provider<void>((ref) {
  final player = ref.watch(nowPlayingProvider);

  ChapterTimes? times() {
    final place = ref.read(listenProvider).place;
    final verses = ref
        .read(bibleProvider)
        .value
        ?.chapter(place.book, place.chapter)
        .verses;
    if (verses == null || verses.isEmpty) return null;
    return ChapterTimes(verses, speed: ref.read(settingsProvider).listenSpeed);
  }

  ref.listen(listenProvider, (before, now) {
    final there = times();
    // At the end of a chapter, or before anything was played.
    final over = !now.playing && (now.verse == null || before == null);
    if (over || there == null) {
      player.show(null).ignore();
      return;
    }
    final paused = !now.playing && before!.playing;
    // Moving about while nothing plays needs no player.
    if (!now.playing && !paused) return;
    player
        .show(
          Playing(
            title: now.place.title,
            subtitle: 'Verse ${now.verse ?? there.verses.first.number}',
            length: there.length,
            position: there.startOf(now.verse),
            playing: now.playing,
            waiting: now.waiting,
          ),
        )
        .ignore();
  });

  final orders = player.orders.listen((order) {
    final controller = ref.read(listenProvider.notifier);
    switch (order) {
      case PlayOrder():
        if (!ref.read(listenProvider).playing) controller.play();
      case PauseOrder():
        controller.pause();
      case StepOrder(:final by):
        controller.step(by);
      case SeekOrder(:final position):
        final there = times();
        if (there != null) controller.goTo(there.verseAt(position));
    }
  });
  ref.onDispose(orders.cancel);
});
